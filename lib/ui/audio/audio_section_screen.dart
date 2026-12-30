import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/active_selection_host.dart';
import '../../core/selection/selection_controller.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/audio_artwork_cache.dart';
import '../../data/media/audio_tag_indexer.dart';
import '../../data/media/file_reference_migrator.dart';
import '../../data/media/folder_tree_builder.dart';
import '../../data/media/library_query_processor.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../data/playlists/audio_smart_playlists_builder.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/stats/audio_stats_store.dart';
import '../../data/store/audio_customization_store.dart';
import '../../data/store/audio_lyrics_store.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../components/media_actions/media_action_system.dart';
import '../components/oh_dialogs.dart';
import '../library/file_operations_sheets.dart';
import '../navigation/oh_main_shell.dart';
import '../player/player_controller.dart';
import '../stats/watch_stats_screen.dart';
import 'audio_browse_tag_views.dart';
import 'audio_cover_picker_sheet.dart';
import 'audio_cover_viewer_screen.dart';
import 'audio_cutter_sheet.dart';
import 'audio_favorite_categories_sheet.dart';
import 'audio_favorites_view.dart';
import 'audio_folder_tree_view.dart';
import 'audio_playback_notifier.dart';
import 'audio_queue_sheet.dart';
import 'audio_speed_pitch_sheet.dart';
import 'audio_tabs_customize_sheet.dart';
import 'audio_tag_editor_sheet.dart';
import 'full_audio_player_sheet.dart';
import 'global_audio_mini_bar.dart';

export 'audio_playback_notifier.dart';

/// Shared in-memory cache of the scanned audio library so switching away from
/// and back to the Audio tab inside [OHMainShell] renders 2,000+ tracks in 0ms
/// without re-scanning Android MediaStore or flashing a spinner.
class _AudioLibraryCacheState {
  const _AudioLibraryCacheState({
    this.loaded = false,
    this.hasPermission = false,
    this.tracks = const [],
    this.savedSort,
  });

  final bool loaded;
  final bool hasPermission;
  final List<AudioItem> tracks;
  final MediaSortConfig? savedSort;
}

class _AudioLibraryCacheNotifier extends Notifier<_AudioLibraryCacheState> {
  @override
  _AudioLibraryCacheState build() => const _AudioLibraryCacheState();

  void update({required bool hasPermission, required List<AudioItem> tracks}) {
    state = _AudioLibraryCacheState(
      loaded: true,
      hasPermission: hasPermission,
      tracks: tracks,
      savedSort: state.savedSort,
    );
  }

  void updateSort(MediaSortConfig sort) {
    state = _AudioLibraryCacheState(
      loaded: state.loaded,
      hasPermission: state.hasPermission,
      tracks: state.tracks,
      savedSort: sort,
    );
  }
}

final _audioLibraryCacheProvider =
    NotifierProvider<_AudioLibraryCacheNotifier, _AudioLibraryCacheState>(
  _AudioLibraryCacheNotifier.new,
);

typedef _AudioPlaybackUiSlice = ({
  String? activeTrackUri,
  bool isPlaying,
  int queueLength,
  int queuesLength,
});

class _AudioFolderGroup {
  const _AudioFolderGroup({
    required this.folderId,
    required this.folderName,
    required this.folderPath,
    required this.tracks,
    required this.totalSizeBytes,
  });

  final String folderId;
  final String folderName;
  final String folderPath;
  final List<AudioItem> tracks;
  final int totalSizeBytes;
}

class _AudioPlaylistView {
  const _AudioPlaylistView({
    required this.playlist,
    required this.tracks,
  });

  final Playlist playlist;
  final List<AudioItem> tracks;

  int get totalDurationMs => tracks.fold<int>(
        0,
        (sum, t) => sum + (t.durationMs > 0 ? t.durationMs : 0),
      );
}

class AudioSectionScreen extends ConsumerStatefulWidget {
  const AudioSectionScreen({
    super.key,
    required this.skipBackwardSeconds,
    required this.skipForwardSeconds,
    this.engineFactory,
  });

  final int skipBackwardSeconds;
  final int skipForwardSeconds;
  final PlayerEngineFactory? engineFactory;

  @override
  ConsumerState<AudioSectionScreen> createState() => _AudioSectionScreenState();
}

class _AudioSectionScreenState extends ConsumerState<AudioSectionScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _tabsScrollCtrl = ScrollController();
  final SelectionController _selectionCtrl = SelectionController();
  final Map<AudioSectionTabId, GlobalKey> _tabChipItemKeys = {
    for (final tab in AudioSectionTabId.values) tab: GlobalKey(),
  };

  bool _hasPermission = false;
  bool _isLoading = true;
  bool _isFileOpBusy = false;
  bool _isHeaderCollapsed = false;
  double _headerScrollDelta = 0.0;
  List<AudioItem> _tracks = const [];
  List<AudioFolderConfig> _folderConfigs = const [];
  List<Playlist> _audioPlaylists = const [];
  List<PlaylistItem> _allPlaylistItems = const [];
  Map<String, VideoHistory> _audioHistoryByUri = const {};

  String _query = '';
  MediaSortConfig _sortConfig = const MediaSortConfig(
    field: MediaSortField.dateAdded,
    direction: SortDirection.desc,
  );
  bool _hasUserSelectedSort = false;

  static const _kAudioSortFieldPref = 'audio_section_sort_field_v1';
  static const _kAudioSortDirPref = 'audio_section_sort_dir_v1';
  static const _kSelectionOwnerId = 'audio_section_screen';
  static const _kShellBackOwnerId = 'audio';
  static final RegExp _rtlCharRegex = RegExp(r'[\u0590-\u08FF]');

  // Memoized derived collections so 2,000+ track libraries never re-sort,
  // re-split artists, or rebuild smart playlists unnecessarily on rebuilds.
  List<AudioItem>? _memoEffectiveSrcTracks;
  Map<String, AudioTagOverride>? _memoEffectiveOverrides;
  List<AudioItem> _memoEffectiveTracks = const [];
  Map<String, String> _memoSearchBlobByUri = const {};

  List<AudioItem>? _memoPresentationSrcTracks;
  String? _memoPresentationLocale;
  Map<String, ({String metaLine, TextDirection? titleDir})>
      _memoTrackPresentationByUri = const {};

  List<AudioItem>? _memoFilteredEffective;
  List<AudioFolderConfig>? _memoFilteredFolderCfgs;
  int? _memoFilteredMinDur;
  MediaSortConfig? _memoFilteredSort;
  Map<String, VideoHistory>? _memoFilteredHist;
  List<AudioItem> _memoLibraryFiltered = const [];

  List<AudioItem>? _memoVisibleSrc;
  String? _memoVisibleQuery;
  List<AudioItem> _memoVisibleTracks = const [];

  List<AudioItem>? _memoTagSrc;
  AudioTagSplitConfig? _memoTagCfg;
  String? _memoTagQuery;
  Map<String, AudioExtraMeta>? _memoTagAudioMeta;
  Map<String, AudioTagOverride>? _memoTagOverrides;
  AudioTagIndex _memoTagIndex = const AudioTagIndex();

  List<AudioItem>? _memoSmartSrc;
  AudioListeningStatsState? _memoSmartStats;
  Map<String, VideoHistory>? _memoSmartHist;
  List<AudioSmartPlaylist> _memoSmartPlaylists = const [];

  List<AudioItem>? _memoFolderSrc;
  Map<String, String>? _memoFolderOverrides;
  String? _memoFolderLocale;
  List<_AudioFolderGroup> _memoFolderGroups = const [];

  List<AudioItem>? _memoFavSrc;
  Map<String, AudioExtraMeta>? _memoFavMeta;
  String? _memoFavCatId;
  List<AudioItem> _memoAllFavorites = const [];
  List<AudioItem> _memoFilteredFavorites = const [];
  AudioSectionTabId _activeTab = AudioSectionTabId.tracks;
  String? _selectedFolderId;
  int? _selectedPlaylistId;
  AudioSmartPlaylistKind? _selectedSmartPlaylistKind;
  final ValueNotifier<String?> _selectedArtistNotifier =
      ValueNotifier<String?>(null);
  final ValueNotifier<String?> _selectedAlbumNotifier =
      ValueNotifier<String?>(null);
  final ValueNotifier<String?> _selectedGenreNotifier =
      ValueNotifier<String?>(null);
  bool _viewingFavorites = false;
  String? _selectedFavoriteCategoryId;
  final ValueNotifier<List<String>> _folderTreeSegments =
      ValueNotifier<List<String>>(const []);

  String? get _selectedArtistName => _selectedArtistNotifier.value;
  set _selectedArtistName(String? value) {
    if (_selectedArtistNotifier.value != value) {
      _selectedArtistNotifier.value = value;
    }
  }

  String? get _selectedAlbumName => _selectedAlbumNotifier.value;
  set _selectedAlbumName(String? value) {
    if (_selectedAlbumNotifier.value != value) {
      _selectedAlbumNotifier.value = value;
    }
  }

  String? get _selectedGenreName => _selectedGenreNotifier.value;
  set _selectedGenreName(String? value) {
    if (_selectedGenreNotifier.value != value) {
      _selectedGenreNotifier.value = value;
    }
  }

  late final ActiveSelectionHostNotifier _selectionHostNotifier;
  late final ShellBackRegistryNotifier _shellBackRegistryNotifier;
  Timer? _coldPlayerShortcutTimeout;
  bool _waitingForColdPlayerTrack = false;

  StreamSubscription<void>? _audioChangeSub;
  StreamSubscription<List<AudioFolderConfig>>? _folderCfgSub;
  StreamSubscription<List<Playlist>>? _playlistsSub;
  StreamSubscription<List<PlaylistItem>>? _playlistItemsSub;
  StreamSubscription<List<VideoHistory>>? _audioHistorySub;
  Timer? _audioChangeDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectionHostNotifier = ref.read(activeSelectionHostProvider.notifier);
    _shellBackRegistryNotifier = ref.read(shellBackRegistryProvider.notifier);
    _selectionCtrl.addListener(_syncSelectionHost);
    _folderTreeSegments.addListener(_onFolderTreeSegmentsChanged);
    unawaited(_loadPersistedSort());
    Future.microtask(() {
      if (!mounted) return;
      _shellBackRegistryNotifier.register(_kShellBackOwnerId, _handleHardwareBack);
      ref.read(audioPlaybackProvider.notifier).syncSkipSeconds(
            widget.skipBackwardSeconds,
            widget.skipForwardSeconds,
          );
    });
    _bindStreams();
    final cachedLib = ref.read(_audioLibraryCacheProvider);
    if (cachedLib.savedSort != null) {
      _sortConfig = cachedLib.savedSort!;
      _hasUserSelectedSort = true;
    }
    if (cachedLib.loaded && cachedLib.hasPermission) {
      _hasPermission = true;
      _tracks = cachedLib.tracks;
      _isLoading = false;
      Future.microtask(() {
        if (mounted) _maybeConsumePendingShortcut();
      });
    } else {
      _checkAndLoad();
    }
  }

  void _onFolderTreeSegmentsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  bool _handleHardwareBack() {
    if (!mounted) return false;
    if (_selectionCtrl.isSelectionMode) {
      _selectionCtrl.exit();
      return true;
    }
    if (_viewingFavorites) {
      setState(() {
        _viewingFavorites = false;
        _selectedFavoriteCategoryId = null;
      });
      return true;
    }
    if (_selectedSmartPlaylistKind != null) {
      setState(() => _selectedSmartPlaylistKind = null);
      return true;
    }
    if (_selectedArtistName != null) {
      setState(() => _selectedArtistName = null);
      return true;
    }
    if (_selectedAlbumName != null) {
      setState(() => _selectedAlbumName = null);
      return true;
    }
    if (_selectedGenreName != null) {
      setState(() => _selectedGenreName = null);
      return true;
    }
    if (_selectedFolderId != null) {
      setState(() => _selectedFolderId = null);
      return true;
    }
    if (_selectedPlaylistId != null) {
      setState(() => _selectedPlaylistId = null);
      return true;
    }
    final customization = ref.read(audioCustomizationProvider);
    final visibleTabs = customization.visibleTabs;
    final effectiveActiveTab =
        visibleTabs.contains(_activeTab) ? _activeTab : visibleTabs.first;
    if (effectiveActiveTab == AudioSectionTabId.folders &&
        customization.audioFoldersHierarchical &&
        _folderTreeSegments.value.isNotEmpty) {
      final segs = _folderTreeSegments.value;
      _folderTreeSegments.value = segs.sublist(0, segs.length - 1);
      return true;
    }
    return false;
  }

  void _bindStreams() {
    final store = ref.read(dataStoreProvider);
    final bridge = ref.read(platformBridgeProvider);

    _folderCfgSub = store.watchAudioFolderConfigs().listen((rows) {
      if (!mounted) return;
      setState(() => _folderConfigs = rows);
    });
    _playlistsSub = store.watchPlaylistsByMediaType('audio').listen((rows) {
      if (!mounted) return;
      setState(() {
        _audioPlaylists = rows;
        if (_selectedPlaylistId != null &&
            !rows.any((p) => p.id == _selectedPlaylistId)) {
          _selectedPlaylistId = null;
        }
      });
    });
    _playlistItemsSub = store.watchAllPlaylistItems().listen((rows) {
      if (!mounted) return;
      setState(() => _allPlaylistItems = rows);
    });
    _audioHistorySub = store
        .watchRecentMediaHistory(limit: 200, mediaType: 'audio')
        .listen((rows) {
      if (!mounted) return;
      final nextMap = <String, VideoHistory>{
        for (final h in rows) h.contentUri: h,
      };
      // Periodic 15s history ticks during active playback only nudge the active
      // track's lastPositionMs. Skip rebuilding the entire 2,796-track screen
      // unless URIs changed, recentlyPlayed sort is active, playlists tab is
      // active, or a track's visible progress bar shifted by >= 2%.
      final needsImmediateUpdate =
          _sortConfig.field == MediaSortField.recentlyPlayed ||
              _activeTab == AudioSectionTabId.playlists ||
              _selectedSmartPlaylistKind != null ||
              nextMap.length != _audioHistoryByUri.length;
      if (!needsImmediateUpdate) {
        var visuallyChanged = false;
        for (final entry in nextMap.entries) {
          final prev = _audioHistoryByUri[entry.key];
          if (prev == null ||
              prev.isCompleted != entry.value.isCompleted ||
              prev.durationMs != entry.value.durationMs) {
            visuallyChanged = true;
            break;
          }
          if (entry.value.durationMs > 0) {
            final prevPct = (prev.lastPositionMs * 50) ~/ entry.value.durationMs;
            final nextPct =
                (entry.value.lastPositionMs * 50) ~/ entry.value.durationMs;
            if (prevPct != nextPct) {
              visuallyChanged = true;
              break;
            }
          }
        }
        if (!visuallyChanged) {
          _audioHistoryByUri = nextMap;
          return;
        }
      }
      setState(() => _audioHistoryByUri = nextMap);
    });
    _audioChangeSub = bridge.audioLibraryChangedEvents.listen((_) {
      _audioChangeDebounce?.cancel();
      _audioChangeDebounce = Timer(const Duration(milliseconds: 500), () {
        if (mounted) unawaited(_checkAndLoad());
      });
    });
  }

  @override
  void didUpdateWidget(covariant AudioSectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.skipBackwardSeconds != widget.skipBackwardSeconds ||
        oldWidget.skipForwardSeconds != widget.skipForwardSeconds) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(audioPlaybackProvider.notifier).syncSkipSeconds(
              widget.skipBackwardSeconds,
              widget.skipForwardSeconds,
            );
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lifecycle pause/resume is handled centrally by OHMainShell.
  }

  Future<void> _checkAndLoad() async {
    try {
      final service = ref.read(mediaSourceServiceProvider);
      final granted = await service.hasAudioAccess();
      if (!mounted) return;
      if (!granted) {
        ref
            .read(_audioLibraryCacheProvider.notifier)
            .update(hasPermission: false, tracks: const []);
        setState(() {
          _hasPermission = false;
          _isLoading = false;
        });
        return;
      }
      final list = await service.scanLocalAudio();
      if (!mounted) return;
      ref
          .read(_audioLibraryCacheProvider.notifier)
          .update(hasPermission: true, tracks: list);
      setState(() {
        _hasPermission = true;
        _tracks = list;
        _isLoading = false;
      });
      _selectionCtrl.pruneMissing(list.map((t) => t.contentUri).toSet());
      _maybeConsumePendingShortcut();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _requestPermission() async {
    try {
      final service = ref.read(mediaSourceServiceProvider);
      final granted = await service.requestAudioAccess();
      if (!mounted) return;
      if (granted) {
        final list = await service.scanLocalAudio();
        if (!mounted) return;
        ref
            .read(_audioLibraryCacheProvider.notifier)
            .update(hasPermission: true, tracks: list);
        setState(() {
          _hasPermission = true;
          _tracks = list;
          _isLoading = false;
        });
        _selectionCtrl.pruneMissing(list.map((t) => t.contentUri).toSet());
        _maybeConsumePendingShortcut();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  // --- Filtering, Folder Derivation & Sorting ---

  String _folderIdFor(AudioItem t) {
    if (t.folderId.trim().isNotEmpty) return t.folderId.trim();
    if (t.filePath.trim().isNotEmpty) {
      return p.dirname(t.filePath.trim()).toLowerCase();
    }
    if (t.folderName.trim().isNotEmpty) return t.folderName.trim().toLowerCase();
    return 'local_audio';
  }

  String _folderPathFor(AudioItem t) {
    if (t.filePath.trim().isNotEmpty) return p.dirname(t.filePath.trim());
    return '';
  }

  String _folderNameFor(AudioItem t, AppLocalizations l10n) {
    if (t.folderName.trim().isNotEmpty) return t.folderName.trim();
    if (t.filePath.trim().isNotEmpty) {
      final base = p.basename(p.dirname(t.filePath.trim()));
      if (base.isNotEmpty) return base;
    }
    return l10n.audioLocalAlbumDefault;
  }

  String _localizedArtist(AudioItem track, AppLocalizations l10n) {
    final raw = track.artist.trim();
    if (raw.isEmpty ||
        raw.toLowerCase() == 'unknown artist' ||
        raw == '<unknown>') {
      return l10n.unknownArtistLabel;
    }
    return raw;
  }

  String _localizedAlbum(AudioItem track, AppLocalizations l10n) {
    final raw = track.album.trim();
    if (raw.isEmpty || raw.toLowerCase() == 'local audio') {
      return l10n.audioLocalAlbumDefault;
    }
    if (raw.toLowerCase() == 'video audio') {
      return l10n.audioVideoSourceLabel;
    }
    return raw;
  }

  List<AudioItem> _effectiveTracksFor(AudioCustomizationState customization) {
    if (customization.tagOverrides.isEmpty || _tracks.isEmpty) return _tracks;
    return _tracks.map((t) {
      final ov = customization.tagOverrideFor(t.contentUri);
      if (ov == null || ov.isEmpty) return t;
      return t.copyWith(
        title: ov.title ?? t.title,
        artist: ov.artist ?? t.artist,
        album: ov.album ?? t.album,
        albumArtist: ov.albumArtist ?? t.albumArtist,
        genre: ov.genre ?? t.genre,
        year: ov.year ?? t.year,
        trackNumber: ov.trackNumber ?? t.trackNumber,
        comment: ov.comment ?? t.comment,
      );
    }).toList(growable: false);
  }

  List<AudioItem> _computeVisibleTracks(
    List<AudioItem> sourceTracks,
    int minDurationSec, {
    bool applySearch = true,
  }) {
    final configById = <String, AudioFolderConfig>{
      for (final c in _folderConfigs) c.folderId: c,
    };
    final configByPath = <String, AudioFolderConfig>{
      for (final c in _folderConfigs)
        if (c.folderPath.trim().isNotEmpty)
          c.folderPath.replaceAll('\\', '/').trim().toLowerCase(): c,
    };

    final minMs = minDurationSec > 0 ? minDurationSec * 1000 : 0;
    final filtered = sourceTracks.where((t) {
      if (minMs > 0 && t.durationMs > 0 && t.durationMs < minMs) {
        return false;
      }
      final fid = _folderIdFor(t);
      final cfg = configById[fid] ??
          (t.filePath.trim().isNotEmpty
              ? configByPath[p
                  .dirname(t.filePath.trim())
                  .replaceAll('\\', '/')
                  .toLowerCase()]
              : null);
      if (cfg != null && (cfg.isExcluded || !cfg.isIncluded)) {
        return false;
      }
      if (applySearch && _query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        final matches = t.title.toLowerCase().contains(q) ||
            t.artist.toLowerCase().contains(q) ||
            t.album.toLowerCase().contains(q) ||
            t.albumArtist.toLowerCase().contains(q) ||
            t.genre.toLowerCase().contains(q) ||
            t.folderName.toLowerCase().contains(q);
        if (!matches) return false;
      }
      return true;
    }).toList();

    if (!_hasUserSelectedSort) return filtered;
    return LibraryQueryProcessor.sortAudio(
      filtered,
      _sortConfig,
      historyMap: _audioHistoryByUri,
    );
  }

  List<_AudioFolderGroup> _buildFolderGroups(
    List<AudioItem> tracks,
    AppLocalizations l10n,
    AudioCustomizationState customization,
  ) {
    final map = <String, List<AudioItem>>{};
    final nameMap = <String, String>{};
    final pathMap = <String, String>{};
    for (final t in tracks) {
      final fid = _folderIdFor(t);
      map.putIfAbsent(fid, () => <AudioItem>[]).add(t);
      nameMap.putIfAbsent(fid, () => _folderNameFor(t, l10n));
      pathMap.putIfAbsent(fid, () => _folderPathFor(t));
    }
    final groups = <_AudioFolderGroup>[
      for (final entry in map.entries)
        () {
          final folderPath = pathMap[entry.key] ?? '';
          final overrideName =
              (folderPath.isNotEmpty
                  ? customization.folderDisplayNameFor(folderPath)
                  : null) ??
              customization.folderDisplayNameFor(entry.key);
          final resolvedName =
              (overrideName != null && overrideName.trim().isNotEmpty)
                  ? overrideName.trim()
                  : (nameMap[entry.key] ?? l10n.audioLocalAlbumDefault);
          return _AudioFolderGroup(
            folderId: entry.key,
            folderName: resolvedName,
            folderPath: folderPath,
            tracks: entry.value,
            totalSizeBytes: entry.value.fold<int>(
              0,
              (sum, t) => sum + (t.sizeBytes > 0 ? t.sizeBytes : 0),
            ),
          );
        }(),
    ];
    groups.sort(
      (a, b) => a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase()),
    );
    return groups;
  }

  List<_AudioPlaylistView> _buildAudioPlaylists(List<AudioItem> effectiveTracks) {
    final byUri = <String, AudioItem>{
      for (final t in effectiveTracks) t.contentUri: t,
    };
    final itemsByPlaylist = <int, List<PlaylistItem>>{};
    for (final item in _allPlaylistItems) {
      itemsByPlaylist.putIfAbsent(item.playlistId, () => []).add(item);
    }
    return [
      for (final pl in _audioPlaylists)
        () {
          final rows = List<PlaylistItem>.of(itemsByPlaylist[pl.id] ?? const [])
            ..sort((a, b) => a.position.compareTo(b.position));
          final resolved = <AudioItem>[];
          for (final row in rows) {
            final t = byUri[row.contentUri];
            if (t != null) resolved.add(t);
          }
          return _AudioPlaylistView(playlist: pl, tracks: resolved);
        }(),
    ];
  }

  Future<void> _loadPersistedSort() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fieldKey = prefs.getString(_kAudioSortFieldPref);
      final dirKey = prefs.getString(_kAudioSortDirPref);
      if (fieldKey == null || fieldKey.isEmpty || !mounted) return;
      final field = MediaSortField.fromKey(fieldKey);
      final dir = SortDirection.fromKey(dirKey ?? 'desc');
      final next = MediaSortConfig(field: field, direction: dir);
      ref.read(_audioLibraryCacheProvider.notifier).updateSort(next);
      if (_hasUserSelectedSort && _sortConfig == next) return;
      setState(() {
        _sortConfig = next;
        _hasUserSelectedSort = true;
      });
    } catch (_) {}
  }

  Future<void> _persistSort(MediaSortConfig config) async {
    ref.read(_audioLibraryCacheProvider.notifier).updateSort(config);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kAudioSortFieldPref, config.field.key);
      await prefs.setString(_kAudioSortDirPref, config.direction.key);
    } catch (_) {}
  }

  String _fileNameWithExt(AudioItem track) {
    if (track.filePath.trim().isNotEmpty) {
      final base = p.basename(track.filePath.trim());
      if (base.isNotEmpty) return base;
    }
    final title = track.title.trim();
    if (p.extension(title).isNotEmpty) return title;
    final mime = track.mimeType.toLowerCase();
    final ext = switch (mime) {
      'audio/mpeg' || 'audio/mp3' => '.mp3',
      'audio/mp4' || 'audio/x-m4a' || 'audio/m4a' => '.m4a',
      'audio/flac' || 'audio/x-flac' => '.flac',
      'audio/wav' || 'audio/x-wav' => '.wav',
      'audio/ogg' => '.ogg',
      'audio/opus' => '.opus',
      'audio/aac' => '.aac',
      _ => '',
    };
    return '$title$ext';
  }

  // --- Audio File Operations & Context Menus ---

  FileReferenceMigrator _buildMigrator() {
    final store = ref.read(dataStoreProvider);
    final ext = ref.read(extendedMetadataProvider.notifier);
    final audioStats = ref.read(audioListeningStatsProvider.notifier);
    final audioCustomization = ref.read(audioCustomizationProvider.notifier);
    final audioLyrics = ref.read(audioLyricsProvider.notifier);
    final widgetSync = ref.read(continueWatchingWidgetSyncProvider);
    return FileReferenceMigrator(
      store,
      onExtendedMetadataMigrate: (oldUri, newUri, {newTitle}) {
        ext.migrateVideoUri(oldUri, newUri);
        audioStats.migrateTrackUri(oldUri, newUri, newTitle: newTitle);
        unawaited(audioCustomization.migrateTrackUri(oldUri, newUri));
        unawaited(audioLyrics.migrateTrackUri(oldUri, newUri));
      },
      onExtendedMetadataDelete: (uri) => ext.deleteVideoExtra(uri),
      onWidgetSyncNeeded: () => widgetSync.syncNow(force: true),
    );
  }

  Future<void> _handleTrackAction(
    AudioItem track,
    MediaAction action,
    List<AudioItem> currentList,
    int indexInList,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final audioNotifier = ref.read(audioPlaybackProvider.notifier);
    final bridge = ref.read(platformBridgeProvider);

    switch (action) {
      case MediaAction.play:
        await audioNotifier.playTrack(
          track,
          engineFactory: widget.engineFactory,
          queue: currentList,
          startIndex: indexInList,
        );
      case MediaAction.playNext:
        audioNotifier.playNext(track);
        if (mounted) showOhSnackBar(context, l10n.audioAddedToQueue);
      case MediaAction.addToQueue:
        audioNotifier.addToQueue(track);
        if (mounted) showOhSnackBar(context, l10n.audioAddedToQueue);
      case MediaAction.addToPlaylist:
        await _showAddAudioToPlaylistSheet([track.contentUri]);
      case MediaAction.favorite:
        ref
            .read(extendedMetadataProvider.notifier)
            .toggleAudioFavorite(track.contentUri);
      case MediaAction.editTags:
        await _openTagEditor([track]);
      case MediaAction.cutAudio:
        await _openAudioCutter(track);
      case MediaAction.viewCover:
        await _openCoverViewer(track);
      case MediaAction.pinShortcut:
        final fid = _folderIdFor(track);
        await _pinAudioShortcut(
          shortcutId: 'audio_folder_${fid.hashCode.abs()}',
          label: _folderNameFor(track, l10n),
          targetType: 'folder',
          targetId: fid,
        );
      case MediaAction.share:
        await _shareTracks([track]);
      case MediaAction.move:
        await _transferTracks([track], isCopy: false);
      case MediaAction.copy:
        await _transferTracks([track], isCopy: true);
      case MediaAction.rename:
        await _renameTrack(track);
      case MediaAction.delete:
        await _moveTracksToRecycleBin([track]);
      case MediaAction.fileInfo:
        await _showAudioInfoSheet(track);
      case MediaAction.openContainingFolder:
        final fid = _folderIdFor(track);
        setState(() {
          _activeTab = AudioSectionTabId.folders;
          _viewingFavorites = false;
          _selectedFolderId = fid;
          _selectedPlaylistId = null;
          _selectedSmartPlaylistKind = null;
          _selectedArtistName = null;
          _selectedAlbumName = null;
          _selectedGenreName = null;
        });
      case MediaAction.openWith:
        await bridge.shareMedia(
          items: [
            {
              'contentUri': track.contentUri,
              'filePath': track.filePath,
              'mimeType':
                  track.mimeType.isNotEmpty ? track.mimeType : 'audio/*',
              'displayName': _fileNameWithExt(track),
            },
          ],
        );
      default:
        break;
    }
  }

  Future<void> _openCoverViewer(AudioItem track) async {
    final meta =
        ref.read(extendedMetadataProvider).audioFor(track.contentUri);
    final overrideCover = ref
        .read(audioCustomizationProvider)
        .tagOverrideFor(track.contentUri)
        ?.customCoverPath;
    final resolvedCustom =
        (meta.customCoverPath?.trim().isNotEmpty == true)
            ? meta.customCoverPath!.trim()
            : (overrideCover?.trim().isNotEmpty == true
                ? overrideCover!.trim()
                : null);
    await AudioCoverViewerScreen.show(
      context,
      track: track,
      customCoverPath: resolvedCustom,
    );
  }

  Future<void> _openTagEditor(List<AudioItem> tracks) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final bridge = ref.read(platformBridgeProvider);
    final customNotifier = ref.read(audioCustomizationProvider.notifier);
    final extNotifier = ref.read(extendedMetadataProvider.notifier);
    final playbackNotifier = ref.read(audioPlaybackProvider.notifier);
    final artworkCache = ref.read(audioArtworkCacheProvider);
    var anyWrittenToFile = false;

    final saved = await AudioTagEditorSheet.show(
      context,
      tracks: tracks,
      onSave: (result) async {
        String? permanentCoverPath;
        if (!result.clearCover &&
            result.coverPath != null &&
            result.coverPath!.trim().isNotEmpty) {
          final primaryUri = result.tracks.first.contentUri;
          final prevCover = ref
                  .read(extendedMetadataProvider)
                  .audioFor(primaryUri)
                  .customCoverPath ??
              ref
                  .read(audioCustomizationProvider)
                  .tagOverrideFor(primaryUri)
                  ?.customCoverPath;
          permanentCoverPath = await persistPermanentAudioCover(
                sourcePath: result.coverPath!,
                contentUri: primaryUri,
                previousCoverPath:
                    result.tracks.length == 1 ? prevCover : null,
              ) ??
              result.coverPath!.trim();
        }

        if (result.writeToFile) {
          for (final t in result.tracks) {
            final writeRes = await bridge.writeAudioTags(
              uri: t.contentUri,
              filePath: t.filePath,
              title: result.title,
              artist: result.artist,
              album: result.album,
              albumArtist: result.albumArtist,
              genre: result.genre,
              year: result.year,
              trackNumber: result.trackNumber,
              comment: result.comment,
              coverPath: permanentCoverPath,
              clearCover: result.clearCover,
            );
            if (writeRes.writtenToFile) {
              anyWrittenToFile = true;
            }
          }
        }

        if (result.isBatch) {
          customNotifier.saveBatchTagOverrides(
            result.tracks.map((t) => t.contentUri),
            AudioTagBatchPatch(
              title: result.title,
              artist: result.artist,
              album: result.album,
              albumArtist: result.albumArtist,
              genre: result.genre,
              year: result.year,
              trackNumber: result.trackNumber,
              comment: result.comment,
              customCoverPath: permanentCoverPath,
              clearCover: result.clearCover,
            ),
          );
        } else {
          final t = result.tracks.first;
          final existing = ref
              .read(audioCustomizationProvider)
              .tagOverrideFor(t.contentUri);
          customNotifier.saveSingleTagOverride(
            AudioTagOverride(
              contentUri: t.contentUri,
              title: result.title,
              artist: result.artist,
              album: result.album,
              albumArtist: result.albumArtist,
              genre: result.genre,
              year: result.year,
              trackNumber: result.trackNumber,
              comment: result.comment,
              customCoverPath: result.clearCover
                  ? null
                  : (permanentCoverPath ?? existing?.customCoverPath),
            ),
          );
        }

        for (final t in result.tracks) {
          if (result.clearCover) {
            final prevPath = ref
                .read(extendedMetadataProvider)
                .audioFor(t.contentUri)
                .customCoverPath;
            if (prevPath != null && prevPath.isNotEmpty) {
              try {
                await FileImage(File(prevPath)).evict();
              } catch (_) {}
            }
            extNotifier.setAudioCustomCover(t.contentUri, clear: true);
          } else if (permanentCoverPath != null &&
              permanentCoverPath.isNotEmpty) {
            extNotifier.setAudioCustomCover(
              t.contentUri,
              filePath: permanentCoverPath,
            );
          }
          if (result.clearCover ||
              permanentCoverPath != null ||
              anyWrittenToFile) {
            artworkCache.evictUri(t.contentUri);
          }
        }

        playbackNotifier.applyTagOverridesToActiveAndQueue(
          ref.read(audioCustomizationProvider),
        );
        playbackNotifier.syncNotificationAndWidget();
        return true;
      },
    );

    if (!mounted || saved != true) return;
    if (tracks.length > 1 && _selectionCtrl.isSelectionMode) {
      _selectionCtrl.exit();
    }
    if (anyWrittenToFile) {
      unawaited(_checkAndLoad());
    }
    showOhSnackBar(
      context,
      anyWrittenToFile
          ? l10n.audioTagSaveSuccessFile
          : l10n.audioTagSaveSuccessLibrary,
      icon: Icons.check_circle_outline_rounded,
    );
  }

  Future<void> _openAudioCutter(AudioItem track) async {
    final bridge = ref.read(platformBridgeProvider);
    final notifier = ref.read(audioPlaybackProvider.notifier);
    await AudioCutterSheet.show(
      context,
      track: track,
      loadWaveform: (uri) => bridge.extractAudioWaveform(uri, sampleCount: 72),
      onExport: ({
        required int startMs,
        required int endMs,
        required String outputName,
        required String format,
        required int fadeInMs,
        required int fadeOutMs,
      }) async {
        final res = await bridge.cutAudioFile(
          uri: track.contentUri,
          startMs: startMs,
          endMs: endMs,
          outputName: outputName,
          format: format,
          fadeInMs: fadeInMs,
          fadeOutMs: fadeOutMs,
        );
        if (res.success && mounted) {
          unawaited(_checkAndLoad());
        }
        return res;
      },
      onPreviewRange: (startMs, endMs) => notifier.startPreviewSegment(
        track,
        startMs,
        endMs,
        engineFactory: widget.engineFactory,
      ),
      onStopPreview: () => unawaited(notifier.stopPreviewSegment()),
    );
  }

  Future<void> _saveSmartPlaylistAsRegular(AudioSmartPlaylist smart) async {
    if (smart.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final store = ref.read(dataStoreProvider);
    final name = AudioSmartPlaylistsSection.titleForKind(smart.kind, l10n);
    final id = await store.createPlaylist(name, mediaType: 'audio');
    await store.addVideosToPlaylist(
      id,
      smart.tracks.map((t) => t.contentUri).toList(growable: false),
    );
    if (!mounted) return;
    showOhSnackBar(
      context,
      l10n.audioSmartSavedNotice(name),
      icon: Icons.playlist_add_check_rounded,
    );
  }

  Future<void> _pinAudioShortcut({
    required String shortcutId,
    required String label,
    required String targetType,
    required String targetId,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final res = await ref.read(platformBridgeProvider).pinAudioShortcut(
          shortcutId: shortcutId,
          label: label,
          targetType: targetType,
          targetId: targetId,
        );
    if (!mounted) return;
    if (res.supported && res.requested) {
      showOhSnackBar(
        context,
        l10n.audioShortcutPinned(label),
        icon: Icons.push_pin_rounded,
      );
    } else {
      showOhSnackBar(
        context,
        l10n.audioShortcutUnsupported,
        icon: Icons.info_outline_rounded,
      );
    }
  }

  String _resolveTreeNodeDiskPath(FolderTreeNode node) {
    if (node.directAudios.isNotEmpty &&
        node.directAudios.first.filePath.trim().isNotEmpty) {
      return p.dirname(node.directAudios.first.filePath.trim());
    }
    final summaryPath = node.folderSummary?.dirPath.trim() ?? '';
    if (summaryPath.isNotEmpty) return summaryPath;

    final targetSuffix = '/${node.fullPath}'.toLowerCase();
    for (final t in node.allAudiosRecursive) {
      final fp = t.filePath.replaceAll('\\', '/').trim();
      if (fp.isEmpty) continue;
      final dir = p.dirname(fp);
      final idx = dir.toLowerCase().indexOf(targetSuffix);
      if (idx >= 0) {
        return dir.substring(0, idx + targetSuffix.length);
      }
    }
    return '';
  }

  String _displayNameForTreeNode(
    FolderTreeNode node,
    AudioCustomizationState customization,
  ) {
    final byPath = customization.folderDisplayNameFor(node.fullPath);
    if (byPath != null && byPath.trim().isNotEmpty) return byPath.trim();
    final diskPath = _resolveTreeNodeDiskPath(node);
    if (diskPath.isNotEmpty) {
      final byDisk = customization.folderDisplayNameFor(diskPath);
      if (byDisk != null && byDisk.trim().isNotEmpty) return byDisk.trim();
    }
    if (node.directAudios.isNotEmpty) {
      final fid = node.directAudios.first.folderId;
      final byFid = customization.folderDisplayNameFor(fid);
      if (byFid != null && byFid.trim().isNotEmpty) return byFid.trim();
    }
    return node.name;
  }

  Future<void> _renameAudioFolder({
    required String folderKey,
    required String folderPath,
    required String currentName,
    String? folderId,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final nextName = await OhTextInputDialog.show(
      context,
      title: l10n.audioFolderRenameTitle,
      hintText: l10n.audioFolderRenameHint,
      initialValue: currentName,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
    );
    if (!mounted || nextName == null || nextName.trim().isEmpty) return;
    final trimmed = nextName.trim();
    if (trimmed == currentName) return;

    var renamedOnDisk = false;
    if (folderPath.trim().isNotEmpty) {
      final res = await ref.read(platformBridgeProvider).renameAudioFolder(
            folderPath: folderPath.trim(),
            newName: trimmed,
          );
      renamedOnDisk = res.success && res.renamedOnDisk;
    }
    if (!mounted) return;

    final customNotifier = ref.read(audioCustomizationProvider.notifier);
    if (renamedOnDisk) {
      customNotifier.setFolderDisplayNameOverride(folderKey, '');
      if (folderPath.trim().isNotEmpty) {
        customNotifier.setFolderDisplayNameOverride(folderPath.trim(), '');
      }
      if (folderId != null && folderId.trim().isNotEmpty) {
        customNotifier.setFolderDisplayNameOverride(folderId.trim(), '');
      }
      await _checkAndLoad();
    } else {
      customNotifier.setFolderDisplayNameOverride(folderKey, trimmed);
      if (folderPath.trim().isNotEmpty) {
        customNotifier.setFolderDisplayNameOverride(folderPath.trim(), trimmed);
      }
      if (folderId != null && folderId.trim().isNotEmpty) {
        customNotifier.setFolderDisplayNameOverride(folderId.trim(), trimmed);
      }
    }
    if (!mounted) return;
    showOhSnackBar(
      context,
      l10n.audioFolderRenamedSuccess(trimmed),
      icon: Icons.drive_file_rename_outline_rounded,
    );
  }

  static List<String> _treeSegmentsFromFolderTarget(String rawTarget) {
    var normalized = rawTarget.replaceAll('\\', '/').trim();
    const storagePrefixes = [
      'file://',
      '/storage/emulated/0/',
      '/storage/self/primary/',
      '/sdcard/',
    ];
    for (final prefix in storagePrefixes) {
      if (normalized.toLowerCase().startsWith(prefix)) {
        normalized = normalized.substring(prefix.length);
      }
    }
    normalized = normalized.replaceFirst(
      RegExp(r'^/storage/(?!emulated(?:/|$)|self(?:/|$))[^/]+/',
          caseSensitive: false),
      '',
    );
    return normalized
        .split('/')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  void _maybeConsumePendingShortcut([AudioShortcutLaunch? explicitLaunch]) {
    if (!mounted) return;
    final launch = explicitLaunch ?? ref.read(pendingAudioShortcutProvider);
    if (launch == null || launch.isEmpty) return;

    final targetType = launch.targetType.trim().toLowerCase();
    final targetId = launch.targetId.trim();

    if (targetType == 'audio_player') {
      final hasTrack = ref.read(audioPlaybackProvider).activeTrack != null;
      if (!hasTrack) {
        if (!_waitingForColdPlayerTrack) {
          _waitingForColdPlayerTrack = true;
          _coldPlayerShortcutTimeout?.cancel();
          _coldPlayerShortcutTimeout = Timer(const Duration(seconds: 4), () {
            _waitingForColdPlayerTrack = false;
            if (mounted &&
                ref.read(pendingAudioShortcutProvider)?.targetType ==
                    'audio_player') {
              ref.read(pendingAudioShortcutProvider.notifier).clear();
            }
          });
        }
        return;
      }
      _waitingForColdPlayerTrack = false;
      _coldPlayerShortcutTimeout?.cancel();
      _coldPlayerShortcutTimeout = null;
      ref.read(pendingAudioShortcutProvider.notifier).clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(audioPlaybackProvider).activeTrack != null) {
          FullAudioPlayerSheet.show(
            context,
            engineFactory: widget.engineFactory,
            onOpenSleepTimer: () => showAudioSleepTimerSheet(context),
          );
        }
      });
      return;
    }

    if (_isLoading) return;

    ref.read(pendingAudioShortcutProvider.notifier).clear();
    final customization = ref.read(audioCustomizationProvider);

    switch (targetType) {
      case 'folder':
        final visibleTabs = customization.visibleTabs;
        if (!visibleTabs.contains(AudioSectionTabId.folders)) {
          ref
              .read(audioCustomizationProvider.notifier)
              .toggleTabVisibility(AudioSectionTabId.folders);
        }
        final normTarget =
            AudioCustomizationNotifier.normalizeFolderKey(targetId);
        // Resolve matching folderId even if shortcut was created from tree path or vice versa.
        String? matchedFlatFolderId;
        for (final t in _tracks) {
          final fid = _folderIdFor(t);
          final fpath = _folderPathFor(t);
          if (fid == targetId ||
              AudioCustomizationNotifier.normalizeFolderKey(fid) ==
                  normTarget ||
              (fpath.isNotEmpty &&
                  (AudioCustomizationNotifier.normalizeFolderKey(fpath) ==
                          normTarget ||
                      AudioCustomizationNotifier.normalizeFolderKey(fpath)
                          .endsWith('/$normTarget')))) {
            matchedFlatFolderId = fid;
            break;
          }
        }

        if (customization.audioFoldersHierarchical ||
            (matchedFlatFolderId == null && targetId.contains('/'))) {
          var rawSegs = _treeSegmentsFromFolderTarget(targetId);
          if (rawSegs.isEmpty && matchedFlatFolderId != null) {
            final track = _tracks.firstWhere(
              (t) => _folderIdFor(t) == matchedFlatFolderId,
              orElse: () => _tracks.first,
            );
            rawSegs = _treeSegmentsFromFolderTarget(_folderPathFor(track));
          }
          if (rawSegs.isNotEmpty) {
            if (!customization.audioFoldersHierarchical) {
              ref
                  .read(audioCustomizationProvider.notifier)
                  .setAudioFoldersHierarchical(true);
            }
            _folderTreeSegments.value = rawSegs;
          }
          setState(() {
            _activeTab = AudioSectionTabId.folders;
            _viewingFavorites = false;
            _selectedFolderId = null;
            _selectedPlaylistId = null;
            _selectedSmartPlaylistKind = null;
            _selectedArtistName = null;
            _selectedAlbumName = null;
            _selectedGenreName = null;
          });
        } else {
          setState(() {
            _activeTab = AudioSectionTabId.folders;
            _viewingFavorites = false;
            _selectedFolderId =
                matchedFlatFolderId ?? (targetId.isNotEmpty ? targetId : null);
            _selectedPlaylistId = null;
            _selectedSmartPlaylistKind = null;
            _selectedArtistName = null;
            _selectedAlbumName = null;
            _selectedGenreName = null;
          });
        }
      case 'smart_playlist':
        final kind = AudioSmartPlaylistKind.tryFromKey(targetId);
        if (!customization.visibleTabs.contains(AudioSectionTabId.playlists)) {
          ref
              .read(audioCustomizationProvider.notifier)
              .toggleTabVisibility(AudioSectionTabId.playlists);
        }
        setState(() {
          _activeTab = AudioSectionTabId.playlists;
          _viewingFavorites = false;
          _selectedFolderId = null;
          _selectedPlaylistId = null;
          _selectedSmartPlaylistKind = kind;
          _selectedArtistName = null;
          _selectedAlbumName = null;
          _selectedGenreName = null;
        });
      case 'playlist':
        final playlistId = int.tryParse(targetId);
        if (!customization.visibleTabs.contains(AudioSectionTabId.playlists)) {
          ref
              .read(audioCustomizationProvider.notifier)
              .toggleTabVisibility(AudioSectionTabId.playlists);
        }
        setState(() {
          _activeTab = AudioSectionTabId.playlists;
          _viewingFavorites = false;
          _selectedFolderId = null;
          _selectedPlaylistId = playlistId;
          _selectedSmartPlaylistKind = null;
          _selectedArtistName = null;
          _selectedAlbumName = null;
          _selectedGenreName = null;
        });
      case 'queue':
        if (targetId.isNotEmpty) {
          unawaited(
            ref.read(audioPlaybackProvider.notifier).switchQueue(targetId),
          );
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            AudioQueueSheet.show(
              context,
              engineFactory: widget.engineFactory,
            );
          }
        });
      default:
        break;
    }
  }

  void _openTrackActionsSheet(
    AudioItem track,
    List<AudioItem> tracks,
    int index,
    bool isFavorite,
  ) {
    final l10n = AppLocalizations.of(context)!;
    showMediaActionsSheet(
      context,
      title: track.title,
      subtitle:
          '${_localizedArtist(track, l10n)} · ${_localizedAlbum(track, l10n)}',
      actionContext: MediaActionContext.audio,
      isFavorite: isFavorite,
      onAction: (act) => _handleTrackAction(track, act, tracks, index),
    );
  }

  Future<void> _shareTracks(List<AudioItem> tracks) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final bridge = ref.read(platformBridgeProvider);
    final res = await bridge.shareMedia(
      items: tracks
          .map(
            (t) => <String, String>{
              'contentUri': t.contentUri,
              'filePath': t.filePath,
              'mimeType': t.mimeType.isNotEmpty ? t.mimeType : 'audio/*',
              'displayName': _fileNameWithExt(t),
            },
          )
          .toList(),
    );
    if (!mounted) return;
    if (!res.success) {
      showOhSnackBar(context, l10n.shareFailedNotice);
    }
  }

  Future<void> _renameTrack(AudioItem track) async {
    final l10n = AppLocalizations.of(context)!;
    final newName = await OhTextInputDialog.show(
      context,
      title: l10n.videoRename,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      initialValue: track.title,
      hintText: l10n.videoRenameTitle,
    );
    if (!mounted || newName == null || newName.trim().isEmpty) return;
    final trimmed = newName.trim();
    if (trimmed == track.title) return;

    setState(() => _isFileOpBusy = true);
    try {
      final bridge = ref.read(platformBridgeProvider);
      final ext = track.filePath.isNotEmpty ? p.extension(track.filePath) : '';
      final fullName = ext.isNotEmpty && !trimmed.toLowerCase().endsWith(ext.toLowerCase())
          ? '$trimmed$ext'
          : trimmed;
      final res = await bridge.renameFile(
        contentUri: track.contentUri,
        filePath: track.filePath,
        newDisplayName: fullName,
      );
      if (!mounted) return;
      if (res.success) {
        final newUri = (res.newUri?.isNotEmpty == true)
            ? res.newUri!
            : track.contentUri;
        await _buildMigrator().migrateSingle(
          oldUri: track.contentUri,
          newUri: newUri,
          newTitle: trimmed,
          newFolderName: track.folderName,
        );
        await _checkAndLoad();
        if (mounted) {
          showOhSnackBar(context, l10n.videoRenamedSuccess);
        }
      } else {
        showOhSnackBar(context, l10n.fileOpFailed);
      }
    } finally {
      if (mounted) setState(() => _isFileOpBusy = false);
    }
  }

  Future<void> _transferTracks(
    List<AudioItem> tracks, {
    required bool isCopy,
  }) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final bridge = ref.read(platformBridgeProvider);
    final rawFolders = await bridge.getTargetFolders();
    final volumes = await bridge.getExternalStorageVolumesTyped();
    if (!mounted) return;

    final folderOptions = rawFolders
        .map(
          (m) => TargetFolderOption(
            path: m['path']?.toString() ?? '',
            displayName: m['displayName']?.toString() ?? '',
            relativePath: m['relativePath']?.toString() ?? '',
            videoCount: (m['videoCount'] as num?)?.toInt() ?? 0,
          ),
        )
        .where((f) => f.path.isNotEmpty)
        .toList();

    TargetFolderOption? chosen;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => MoveToFolderBottomSheet(
        folders: folderOptions,
        isCopyMode: isCopy,
        title: isCopy
            ? l10n.fileOpCopyToFolderTitle
            : l10n.fileOpMoveToFolderTitle,
        storageVolumes: volumes,
        loadChildren: (dirPath, treeUri) async {
          final entries = await bridge.browseDirectoryEnhanced(
            dirPath: dirPath,
            treeUri: treeUri,
          );
          return entries
              .where((e) => e.isDirectory)
              .map(
                (e) => TargetFolderOption(
                  path: e.path.isNotEmpty ? e.path : e.contentUri,
                  displayName: e.name,
                  relativePath: e.name,
                  treeUri: e.treeUri.isNotEmpty ? e.treeUri : treeUri,
                  isExternal: (treeUri ?? '').isNotEmpty,
                ),
              )
              .toList();
        },
        onCreateFolderInCurrent: (parentPath, parentTreeUri, name) async {
          final created = await bridge.createFolder(
            parentPath: parentPath,
            folderName: name,
            parentTreeUri: parentTreeUri,
          );
          if (!created.success) return null;
          return TargetFolderOption(
            path: created.path.isNotEmpty ? created.path : created.documentUri,
            displayName: created.displayName.isNotEmpty
                ? created.displayName
                : name,
            relativePath: created.relativePath.isNotEmpty
                ? created.relativePath
                : name,
            treeUri: created.treeUri.isNotEmpty
                ? created.treeUri
                : parentTreeUri,
            isExternal: (parentTreeUri ?? '').isNotEmpty,
          );
        },
        onSelectFolder: (target) => chosen = target,
        onConfirm: (target) => chosen = target,
        onCreateFolderAndMove: (parentPath, name) async {
          final created = await bridge.createFolder(
            parentPath: parentPath,
            folderName: name,
          );
          if (created.success) {
            chosen = TargetFolderOption(
              path: created.path,
              displayName: created.displayName,
              relativePath: created.relativePath,
            );
          }
        },
      ),
    );
    if (!mounted || chosen == null) return;
    final target = chosen!;

    final itemsPayload = tracks
        .map(
          (t) => <String, String>{
            'contentUri': t.contentUri,
            'filePath': t.filePath,
            'displayName': _fileNameWithExt(t),
          },
        )
        .toList();

    var policy = FileConflictPolicy.ask;
    final conflictRes = await bridge.checkFileConflicts(
      items: itemsPayload,
      targetDirPath: target.path,
      targetTreeUri: target.treeUri,
    );
    if (!mounted) return;
    if (conflictRes.hasConflicts && conflictRes.conflicts.isNotEmpty) {
      final decision = await showFileConflictDialog(
        context,
        conflictingNames:
            conflictRes.conflicts.map((c) => c.displayName).toList(),
        allowApplyToAll: conflictRes.conflicts.length > 1,
      );
      if (!mounted ||
          decision == null ||
          decision.policy == FileConflictPolicy.cancel) {
        return;
      }
      policy = decision.policy;
    }

    setState(() => _isFileOpBusy = true);
    try {
      final result = isCopy
          ? await bridge.copyFiles(
              items: itemsPayload,
              targetDirPath: target.path,
              targetTreeUri: target.treeUri,
              conflictPolicy: policy.name,
            )
          : await bridge.moveItems(
              items: itemsPayload,
              targetDirPath: target.path,
              targetTreeUri: target.treeUri,
              conflictPolicy: policy.name,
            );
      if (!mounted) return;
      if (!isCopy && result.migratedUriMap.isNotEmpty) {
        await _buildMigrator().migrateBatch([
          for (final e in result.migratedUriMap.entries)
            MediaUriMigration(
              oldUri: e.key,
              newUri: e.value,
              newFolderName: target.displayName,
            ),
        ]);
      }
      _selectionCtrl.exit();
      await _checkAndLoad();
      if (!mounted) return;
      if (result.succeededCount > 0) {
        showOhSnackBar(
          context,
          isCopy
              ? l10n.fileOpCopiedSuccess(result.succeededCount)
              : l10n.fileOpMovedSuccess(result.succeededCount),
        );
      } else {
        showOhSnackBar(context, l10n.fileOpFailed);
      }
    } finally {
      if (mounted) setState(() => _isFileOpBusy = false);
    }
  }

  Future<void> _moveTracksToRecycleBin(List<AudioItem> tracks) async {
    if (tracks.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final bridge = ref.read(platformBridgeProvider);
    final migrator = _buildMigrator();

    setState(() => _isFileOpBusy = true);
    try {
      final payload = <Map<String, dynamic>>[];
      final snapshotsByUri = <String, String>{};
      for (final t in tracks) {
        final snap = await migrator.buildMetadataSnapshotJson(t.contentUri);
        snapshotsByUri[t.contentUri] = snap;
        payload.add({
          'contentUri': t.contentUri,
          'filePath': t.filePath,
          'displayName': _fileNameWithExt(t),
          'itemType': 'audio',
          'mimeType': t.mimeType.isNotEmpty ? t.mimeType : 'audio/*',
          'sizeBytes': t.sizeBytes,
          'durationMs': t.durationMs,
          'folderName': t.folderName,
          'metadataSnapshotJson': snap,
        });
      }

      final res = await bridge.moveToRecycleBin(items: payload);
      if (!mounted) return;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final expiresMs = VideoFileOperationMath.computeExpiresAtMs(nowMs);

      if (res.stagedEntries.isNotEmpty) {
        for (final e in res.stagedEntries) {
          final companion = RecycleBinItemsCompanion.insert(
            id: e.id,
            originalUri: e.originalUri,
            originalPath: e.originalPath,
            originalParentPath: e.originalParentPath,
            originalFolderName: e.originalFolderName,
            displayName: e.displayName,
            itemType: e.itemType,
            mimeType: Value(e.mimeType),
            sizeBytes: Value(e.sizeBytes),
            durationMs: Value(e.durationMs),
            storageVolumeId: Value(e.storageVolumeId),
            storageTreeUri: Value(e.storageTreeUri),
            stagedPath: e.stagedPath,
            childManifestJson: Value(e.childManifestJson),
            metadataSnapshotJson: Value(
              snapshotsByUri[e.originalUri] ?? e.metadataSnapshotJson,
            ),
            deletedAt: e.deletedAt > 0 ? e.deletedAt : nowMs,
            expiresAt: e.expiresAt > 0 ? e.expiresAt : expiresMs,
          );
          await migrator.recordMovedToTrash(recycleBinEntry: companion);
        }
        final activeUri = ref.read(audioPlaybackProvider).activeTrack?.contentUri;
        if (activeUri != null &&
            res.stagedEntries.any((e) => e.originalUri == activeUri)) {
          await ref.read(audioPlaybackProvider.notifier).stopAndClear();
        }
        _selectionCtrl.exit();
        await _checkAndLoad();
        if (mounted) {
          showOhSnackBar(
            context,
            l10n.recycleBinMovedNotice(res.stagedEntries.length),
          );
        }
      } else {
        showOhSnackBar(context, l10n.fileOpFailed);
      }
    } finally {
      if (mounted) setState(() => _isFileOpBusy = false);
    }
  }

  Future<void> _showAudioInfoSheet(AudioItem track) async {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OhBottomSheetContainer(
        title: l10n.mediaInfoTitle,
        subtitle: track.title,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: oh.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: oh.borderHairline),
            ),
            child: Column(
              children: [
                _InfoRow(
                  label: l10n.audioTagFieldTitle,
                  value: track.title,
                  accent: accent,
                ),
                Divider(height: 16, color: oh.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoFolder,
                  value: _folderNameFor(track, l10n),
                  accent: accent,
                ),
                Divider(height: 16, color: oh.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoDuration,
                  value: Formatters.ltrIsolate(
                    Formatters.formatDurationMs(track.durationMs),
                  ),
                  accent: accent,
                ),
                Divider(height: 16, color: oh.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoFileSize,
                  value: Formatters.ltrIsolate(
                    Formatters.formatFileSize(track.sizeBytes),
                  ),
                  accent: accent,
                ),
                Divider(height: 16, color: oh.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoContainer,
                  value: Formatters.ltrIsolate(
                    track.mimeType.isNotEmpty
                        ? track.mimeType
                        : track.formatBadge,
                  ),
                  accent: accent,
                ),
                if (track.filePath.isNotEmpty) ...[
                  Divider(height: 16, color: oh.borderHairline),
                  _InfoRow(
                    label: l10n.mediaInfoPath,
                    value: Formatters.ltrIsolate(track.filePath),
                    accent: accent,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  AudioFolderConfig? _folderConfigFor(String folderId, String folderPath) {
    final normPath = folderPath.replaceAll('\\', '/').trim().toLowerCase();
    for (final c in _folderConfigs) {
      if (c.folderId == folderId) return c;
      if (normPath.isNotEmpty &&
          c.folderPath.trim().isNotEmpty &&
          c.folderPath.replaceAll('\\', '/').trim().toLowerCase() ==
              normPath) {
        return c;
      }
    }
    return null;
  }

  Future<void> _showFolderSpeedPicker({
    required String folderId,
    required String folderName,
    required String folderPath,
    double? currentSpeed,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final selected = await showDialog<double?>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: oh.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: oh.borderHairline),
        ),
        title: Text(
          l10n.audioFolderSpeedDialogTitle(folderName),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: oh.textPrimary,
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final speed in const [
                      0.25,
                      0.5,
                      0.75,
                      1.0,
                      1.25,
                      1.5,
                      1.75,
                      2.0,
                      2.5,
                      3.0,
                    ])
                      ChoiceChip(
                        key: ValueKey('folder_speed_choice_$speed'),
                        showCheckmark: false,
                        label: Text(
                          Formatters.ltrIsolate(
                            AudioSpeedPitchSheet.formatPresetLabel(speed),
                          ),
                        ),
                        selected: currentSpeed != null &&
                            (currentSpeed - speed).abs() < 0.015,
                        selectedColor: accent,
                        backgroundColor: oh.surfaceElevated,
                        labelStyle: TextStyle(
                          color: currentSpeed != null &&
                                  (currentSpeed - speed).abs() < 0.015
                              ? onAccent
                              : oh.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => Navigator.of(ctx).pop(speed),
                      ),
                  ],
                ),
              ),
              if (currentSpeed != null) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const ValueKey('folder_speed_clear_choice'),
                  onPressed: () => Navigator.of(ctx).pop(-1.0),
                  child: Text(l10n.audioFolderSpeedClear),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              l10n.cancelBtn,
              style: TextStyle(color: oh.textSecondary),
            ),
          ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    final double? nextSpeed = selected < 0 ? null : selected;
    await ref.read(audioPlaybackProvider.notifier).setAudioFolderSpeed(
          folderId,
          nextSpeed,
          folderName: folderName,
          folderPath: folderPath,
        );
  }

  // --- Audio Folder Management Sheet (Phase 5.2) ---

  Future<void> _showManageAudioFoldersSheet() async {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final store = ref.read(dataStoreProvider);
    final bridge = ref.read(platformBridgeProvider);

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final oh = ctx.ohColors;
        final onAccent = OHTheme.contrastSafeOnColor(accent);
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final minDur = ref
                    .watch(userPreferencesProvider)
                    .asData
                    ?.value
                    .audioMinDurationSec ??
                0;
            final cfgById = {
              for (final c in _folderConfigs) c.folderId: c,
            };
            // Combine detected folders from tracks + custom persisted folder configs
            final detectedIds = <String, ({String name, String path, int count})>{};
            for (final t in _tracks) {
              final fid = _folderIdFor(t);
              final prev = detectedIds[fid];
              detectedIds[fid] = (
                name: _folderNameFor(t, l10n),
                path: _folderPathFor(t),
                count: (prev?.count ?? 0) + 1,
              );
            }
            for (final c in _folderConfigs) {
              detectedIds.putIfAbsent(
                c.folderId,
                () => (name: c.folderName, path: c.folderPath, count: 0),
              );
            }
            final folderIds = detectedIds.keys.toList()
              ..sort(
                (a, b) => detectedIds[a]!
                    .name
                    .toLowerCase()
                    .compareTo(detectedIds[b]!.name.toLowerCase()),
              );

            return OhBottomSheetContainer(
              title: l10n.audioManageFolders,
              subtitle: l10n.audioTracksCountPlural(_tracks.length),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                children: [
                  // Min Duration Filter Selector
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: oh.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: oh.borderHairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.audioMinDurationTitle,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final sec in const [0, 5, 15, 30, 60])
                              ChoiceChip(
                                showCheckmark: false,
                                label: Text(l10n.audioMinDurationValue(sec)),
                                selected: minDur == sec,
                                selectedColor: accent,
                                backgroundColor: oh.surfaceCard,
                                labelStyle: TextStyle(
                                  color: minDur == sec
                                      ? onAccent
                                      : oh.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) async {
                                  await ref
                                      .read(userPreferencesProvider.notifier)
                                      .setAudioMinDurationSec(sec);
                                  setSheetState(() {});
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Add Custom Folder via SAF + Refresh Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            side: BorderSide(
                              color: accent.withValues(alpha: 0.55),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            final grant = await bridge.requestSafTreeAccess();
                            if (grant == null) return;
                            await store.upsertAudioFolderConfig(
                              AudioFolderConfigsCompanion.insert(
                                folderId: grant.treeUri,
                                folderPath: Value(grant.treeUri),
                                folderName: grant.displayName,
                                isIncluded: const Value(true),
                                isExcluded: const Value(false),
                                updatedAt:
                                    DateTime.now().millisecondsSinceEpoch,
                              ),
                            );
                            await _checkAndLoad();
                            setSheetState(() {});
                          },
                          icon: Icon(
                            Icons.create_new_folder_outlined,
                            size: 18,
                            color: accent,
                          ),
                          label: Text(
                            l10n.extStorageConnectBtn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: oh.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: l10n.extStorageRefresh,
                        onPressed: () async {
                          await _checkAndLoad();
                          setSheetState(() {});
                        },
                        icon: Icon(
                          Icons.refresh_rounded,
                          color: oh.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (folderIds.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          l10n.audioEmpty,
                          style: TextStyle(color: oh.textSecondary),
                        ),
                      ),
                    )
                  else
                    for (final fid in folderIds)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Builder(
                          builder: (_) {
                            final info = detectedIds[fid]!;
                            final cfg = cfgById[fid];
                            final included =
                                cfg == null || (cfg.isIncluded && !cfg.isExcluded);
                            final customSpeed = cfg?.customSpeed;
                            return Container(
                              decoration: BoxDecoration(
                                color: oh.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: included
                                      ? oh.borderHairline
                                      : oh.danger.withValues(alpha: 0.4),
                                ),
                              ),
                              child: ListTile(
                                leading: Icon(
                                  Icons.folder_rounded,
                                  color: included ? accent : oh.textMuted,
                                ),
                                title: Text(
                                  info.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: oh.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    l10n.audioTracksCountPlural(info.count),
                                    included
                                        ? l10n.audioFolderIncludedBadge
                                        : l10n.audioFolderExcludedBadge,
                                    if (customSpeed != null)
                                      Formatters.ltrIsolate(
                                        AudioSpeedPitchSheet.formatPresetLabel(
                                          customSpeed,
                                        ),
                                      ),
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: oh.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      key: ValueKey('manage_folder_speed_$fid'),
                                      tooltip: l10n.audioFolderSpeedSetBtn,
                                      icon: Icon(
                                        Icons.speed_rounded,
                                        size: 18,
                                        color: customSpeed != null
                                            ? accent
                                            : oh.textMuted,
                                      ),
                                      onPressed: () async {
                                        await _showFolderSpeedPicker(
                                          folderId: fid,
                                          folderName: info.name,
                                          folderPath: info.path,
                                          currentSpeed: customSpeed,
                                        );
                                        setSheetState(() {});
                                      },
                                    ),
                                    if (fid.startsWith('content://'))
                                      IconButton(
                                        tooltip: l10n.extStorageRemoveGrant,
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: oh.textMuted,
                                        ),
                                        onPressed: () async {
                                          await store
                                              .deleteAudioFolderConfig(fid);
                                          setSheetState(() {});
                                        },
                                      ),
                                    Switch(
                                      value: included,
                                      activeTrackColor: accent,
                                      activeThumbColor: onAccent,
                                      onChanged: (nextIncluded) async {
                                        await store.setAudioFolderFilter(
                                          fid,
                                          folderPath: info.path,
                                          folderName: info.name,
                                          isIncluded: nextIncluded,
                                          isExcluded: !nextIncluded,
                                        );
                                        unawaited(
                                          ref
                                              .read(
                                                continueWatchingWidgetSyncProvider,
                                              )
                                              .syncNow(force: true),
                                        );
                                        setSheetState(() {});
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- Audio Playlist CRUD (Phase 5.8) ---

  Future<void> _createAudioPlaylist() async {
    final l10n = AppLocalizations.of(context)!;
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.audioPlaylistCreate,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      hintText: l10n.playlistNameHint,
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    await ref
        .read(dataStoreProvider)
        .createPlaylist(name.trim(), mediaType: 'audio');
  }

  Future<void> _renameAudioPlaylist(Playlist pl) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await OhTextInputDialog.show(
      context,
      title: l10n.audioPlaylistRename,
      confirmLabel: l10n.applyBtn,
      cancelLabel: l10n.cancelBtn,
      initialValue: pl.name,
      hintText: l10n.playlistNameHint,
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    await ref.read(dataStoreProvider).renamePlaylist(pl.id, name.trim());
  }

  Future<void> _deleteAudioPlaylist(Playlist pl) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await OhConfirmDialog.show(
      context,
      title: l10n.playlistDeleteConfirmTitle,
      message: l10n.playlistDeleteConfirmBody(pl.name),
      confirmLabel: l10n.audioPlaylistDelete,
      cancelLabel: l10n.cancelBtn,
      isDanger: true,
    );
    if (!mounted || !confirmed) return;
    await ref.read(dataStoreProvider).deletePlaylist(pl.id);
    if (_selectedPlaylistId == pl.id && mounted) {
      setState(() => _selectedPlaylistId = null);
    }
  }

  Future<void> _showAddAudioToPlaylistSheet(List<String> uris) async {
    if (uris.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final store = ref.read(dataStoreProvider);

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final oh = ctx.ohColors;
        return OhBottomSheetContainer(
          title: l10n.audioPlaylistAddBtn,
          subtitle: l10n.audioTracksCountPlural(uris.length),
          trailing: TextButton.icon(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final name = await OhTextInputDialog.show(
                context,
                title: l10n.audioPlaylistCreate,
                confirmLabel: l10n.applyBtn,
                cancelLabel: l10n.cancelBtn,
                hintText: l10n.playlistNameHint,
              );
              if (!mounted || name == null || name.trim().isEmpty) return;
              final id = await store.createPlaylist(
                name.trim(),
                mediaType: 'audio',
              );
              await store.addVideosToPlaylist(id, uris);
              if (mounted) {
                showOhSnackBar(
                  context,
                  l10n.playlistAddedNotice,
                  icon: Icons.playlist_add_check_rounded,
                );
              }
            },
            icon: Icon(Icons.add_rounded, size: 16, color: accent),
            label: Text(
              l10n.audioPlaylistCreate,
              style: TextStyle(color: accent, fontWeight: FontWeight.w700),
            ),
          ),
          child: _audioPlaylists.isEmpty
              ? Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                  child: Center(
                    child: Text(
                      l10n.audioPlaylistEmpty,
                      style: TextStyle(color: oh.textSecondary),
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                  itemCount: _audioPlaylists.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final pl = _audioPlaylists[idx];
                    return Material(
                      color: oh.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Icon(Icons.queue_music_rounded, color: accent),
                        title: Text(
                          pl.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: oh.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () async {
                          await store.addVideosToPlaylist(pl.id, uris);
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            showOhSnackBar(
                              context,
                              l10n.playlistAddedNotice,
                              icon: Icons.playlist_add_check_rounded,
                            );
                          }
                        },
                      ),
                    );
                  },
                ),
        );
      },
    );
  }

  Future<void> _playAudioPlaylistShuffled(List<AudioItem> tracks) async {
    if (tracks.isEmpty) return;
    await ref.read(audioPlaybackProvider.notifier).playShuffled(
          tracks,
          engineFactory: widget.engineFactory,
        );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _coldPlayerShortcutTimeout?.cancel();
    _audioChangeDebounce?.cancel();
    unawaited(_audioChangeSub?.cancel());
    unawaited(_folderCfgSub?.cancel());
    unawaited(_playlistsSub?.cancel());
    unawaited(_playlistItemsSub?.cancel());
    unawaited(_audioHistorySub?.cancel());
    _selectionCtrl.removeListener(_syncSelectionHost);
    _folderTreeSegments.removeListener(_onFolderTreeSegmentsChanged);
    Future.microtask(() {
      try {
        _selectionHostNotifier.clearOverlay(_kSelectionOwnerId);
      } catch (_) {}
      try {
        _shellBackRegistryNotifier.unregister(
          _kShellBackOwnerId,
          _handleHardwareBack,
        );
      } catch (_) {}
    });
    _selectionCtrl.dispose();
    _searchCtrl.dispose();
    _tabsScrollCtrl.dispose();
    _folderTreeSegments.dispose();
    _selectedArtistNotifier.dispose();
    _selectedAlbumNotifier.dispose();
    _selectedGenreNotifier.dispose();
    super.dispose();
  }

  List<AudioItem> _selectedEffectiveTracks() {
    final effective = _effectiveTracksFor(ref.read(audioCustomizationProvider));
    return <AudioItem>[
      for (final t in effective)
        if (_selectionCtrl.isSelected(t.contentUri)) t,
    ];
  }

  Widget _buildAudioSelectionBottomBar(BuildContext context) {
    return _AudioSelectionBottomBar(
      controller: _selectionCtrl,
      isBusy: _isFileOpBusy,
      onEditTags: () => _openTagEditor(_selectedEffectiveTracks()),
      onShare: () => _shareTracks(_selectedEffectiveTracks()),
      onCopy: () => _transferTracks(_selectedEffectiveTracks(), isCopy: true),
      onMove: () => _transferTracks(_selectedEffectiveTracks(), isCopy: false),
      onAddToPlaylist: () => _showAddAudioToPlaylistSheet(
        _selectedEffectiveTracks().map((t) => t.contentUri).toList(),
      ),
      onFavorite: () =>
          _showFavoriteCategoriesForSelection(_selectedEffectiveTracks()),
      onDelete: () => _moveTracksToRecycleBin(_selectedEffectiveTracks()),
    );
  }

  void _syncSelectionHost() {
    if (!mounted) return;
    final host = ref.read(activeSelectionHostProvider.notifier);
    if (!_selectionCtrl.isSelectionMode) {
      host.clearOverlay(_kSelectionOwnerId);
      return;
    }
    host.setOverlay(
      ActiveSelectionOverlay(
        ownerId: _kSelectionOwnerId,
        selectedCount: _selectionCtrl.count,
        onCancel: _selectionCtrl.exit,
        barBuilder: _buildAudioSelectionBottomBar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final oh = context.ohColors;
    final accent = Theme.of(context).colorScheme.primary;
    // Select ONLY coarse playback fields (never positionMs!) so active audio
    // playback produces ZERO rebuilds of this 2,000+ track library screen.
    final audioState = ref.watch(
      audioPlaybackProvider.select(
        (s) => (
          activeTrackUri: s.activeTrack?.contentUri,
          isPlaying: s.isPlaying,
          queueLength: s.queue.length,
          queuesLength: s.queues.length,
        ),
      ),
    );
    final audioNotifier = ref.read(audioPlaybackProvider.notifier);
    final customization = ref.watch(audioCustomizationProvider);
    final minDurationSec = ref.watch(
      userPreferencesProvider.select(
        (v) => v.asData?.value.audioMinDurationSec ?? 0,
      ),
    );
    final favSlice = ref.watch(
      extendedMetadataProvider.select(
        (s) => (
          audioMeta: s.audioMeta,
          categories: s.audioFavoriteCategories,
        ),
      ),
    );
    final audioMeta = favSlice.audioMeta;
    final favoriteCategories = favSlice.categories;
    final effectiveFavCatId = _selectedFavoriteCategoryId != null &&
            favoriteCategories.any((c) => c.id == _selectedFavoriteCategoryId)
        ? _selectedFavoriteCategoryId
        : null;
    if (_selectedFavoriteCategoryId != null && effectiveFavCatId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedFavoriteCategoryId != null) {
          setState(() => _selectedFavoriteCategoryId = null);
        }
      });
    }
    final visibleTabs = customization.visibleTabs;
    final effectiveActiveTab =
        visibleTabs.contains(_activeTab) ? _activeTab : visibleTabs.first;
    if (effectiveActiveTab != _activeTab) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final currentVisible = ref.read(audioCustomizationProvider).visibleTabs;
          if (!currentVisible.contains(_activeTab)) {
            setState(() => _activeTab = currentVisible.first);
          }
        }
      });
    }
    // Only watch listening stats (which flush every 5s during playback) when
    // Smart Playlists are actually visible, preventing background rebuilds.
    final needsSmartPlaylists =
        effectiveActiveTab == AudioSectionTabId.playlists ||
            _selectedSmartPlaylistKind != null;
    final listeningStats = needsSmartPlaylists
        ? ref.watch(audioListeningStatsProvider)
        : const AudioListeningStatsState();

    final isExternallyHosted = GlobalAudioMiniBarHost.isHosted(context);

    ref.listen<int>(audioLibraryRefreshSignalProvider, (_, _) {
      if (mounted) unawaited(_checkAndLoad());
    });
    ref.listen<AudioShortcutLaunch?>(pendingAudioShortcutProvider, (_, next) {
      if (mounted && next != null && !next.isEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _maybeConsumePendingShortcut(next);
        });
      }
    });
    ref.listen<AudioItem?>(
      audioPlaybackProvider.select((s) => s.activeTrack),
      (_, nextTrack) {
        if (mounted &&
            nextTrack != null &&
            ref.read(pendingAudioShortcutProvider)?.targetType ==
                'audio_player') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _maybeConsumePendingShortcut();
          });
        }
      },
    );

    // 1. Memoized effective tracks + pre-indexed lowercase search blobs
    // (recomputed only when tracks or tag overrides change — zero per-keystroke
    // string allocations when typing search queries on older/budget phones!)
    if (!identical(_memoEffectiveSrcTracks, _tracks) ||
        !identical(_memoEffectiveOverrides, customization.tagOverrides)) {
      _memoEffectiveSrcTracks = _tracks;
      _memoEffectiveOverrides = customization.tagOverrides;
      _memoEffectiveTracks = _effectiveTracksFor(customization);
      _memoSearchBlobByUri = <String, String>{
        for (final t in _memoEffectiveTracks)
          t.contentUri:
              '${t.title}\n${t.artist}\n${t.album}\n${t.albumArtist}\n${t.genre}\n${t.folderName}'
                  .toLowerCase(),
      };
    }
    final effectiveTracks = _memoEffectiveTracks;

    if (!identical(_memoPresentationSrcTracks, effectiveTracks) ||
        _memoPresentationLocale != l10n.localeName) {
      _memoPresentationSrcTracks = effectiveTracks;
      _memoPresentationLocale = l10n.localeName;
      _memoTrackPresentationByUri =
          <String, ({String metaLine, TextDirection? titleDir})>{
        for (final t in effectiveTracks)
          t.contentUri: (
            metaLine: [
              _localizedArtist(t, l10n),
              if (_folderNameFor(t, l10n).isNotEmpty) _folderNameFor(t, l10n),
              Formatters.ltrIsolate(t.formatBadge),
              Formatters.ltrIsolate(Formatters.formatDurationMs(t.durationMs)),
              if (t.sizeBytes > 0)
                Formatters.ltrIsolate(Formatters.formatFileSize(t.sizeBytes)),
            ].join(' · '),
            titleDir:
                !_rtlCharRegex.hasMatch(t.title) ? TextDirection.ltr : null,
          ),
      };
    }

    // 2. Memoized sorted/filtered library tracks (recomputed only on filter/sort change)
    final relevantHist = _sortConfig.field == MediaSortField.recentlyPlayed
        ? _audioHistoryByUri
        : null;
    if (!identical(_memoFilteredEffective, effectiveTracks) ||
        !identical(_memoFilteredFolderCfgs, _folderConfigs) ||
        _memoFilteredMinDur != minDurationSec ||
        _memoFilteredSort != _sortConfig ||
        !identical(_memoFilteredHist, relevantHist)) {
      _memoFilteredEffective = effectiveTracks;
      _memoFilteredFolderCfgs = _folderConfigs;
      _memoFilteredMinDur = minDurationSec;
      _memoFilteredSort = _sortConfig;
      _memoFilteredHist = relevantHist;
      _memoLibraryFiltered = _computeVisibleTracks(
        effectiveTracks,
        minDurationSec,
        applySearch: false,
      );
    }
    final libraryFilteredTracks = _memoLibraryFiltered;

    // 3. Memoized search-filtered visible tracks (O(N) zero-allocation lookup!)
    if (!identical(_memoVisibleSrc, libraryFilteredTracks) ||
        _memoVisibleQuery != _query) {
      _memoVisibleSrc = libraryFilteredTracks;
      _memoVisibleQuery = _query;
      final q = _query.trim().toLowerCase();
      _memoVisibleTracks = q.isEmpty
          ? libraryFilteredTracks
          : libraryFilteredTracks
              .where(
                (t) => (_memoSearchBlobByUri[t.contentUri] ?? '').contains(q),
              )
              .toList(growable: false);
    }
    final visibleTracks = _memoVisibleTracks;

    // 4. LAZY & Memoized Tag Index (Artists/Albums/Genres): 0ms on Tracks/Folders!
    final needsTagIndex = effectiveActiveTab == AudioSectionTabId.artists ||
        effectiveActiveTab == AudioSectionTabId.albums ||
        effectiveActiveTab == AudioSectionTabId.genres;
    late final AudioTagIndex tagIndex;
    if (!needsTagIndex) {
      tagIndex = const AudioTagIndex();
    } else {
      if (!identical(_memoTagSrc, libraryFilteredTracks) ||
          _memoTagCfg != customization.tagSplitConfig ||
          _memoTagQuery != _query ||
          !identical(_memoTagAudioMeta, audioMeta) ||
          !identical(_memoTagOverrides, customization.tagOverrides)) {
        final customCoversByUri = <String, String>{};
        audioMeta.forEach((uri, meta) {
          final path = meta.customCoverPath?.trim() ?? '';
          if (path.isNotEmpty) customCoversByUri[uri] = path;
        });
        customization.tagOverrides.forEach((uri, ov) {
          final path = ov.customCoverPath?.trim() ?? '';
          if (path.isNotEmpty) customCoversByUri.putIfAbsent(uri, () => path);
        });
        _memoTagSrc = libraryFilteredTracks;
        _memoTagCfg = customization.tagSplitConfig;
        _memoTagQuery = _query;
        _memoTagAudioMeta = audioMeta;
        _memoTagOverrides = customization.tagOverrides;
        _memoTagIndex = AudioTagIndexer.index(
          libraryFilteredTracks,
          config: customization.tagSplitConfig,
          query: _query,
          customCoversByUri: customCoversByUri,
        );
      }
      tagIndex = _memoTagIndex;
    }

    // 5. LAZY & Memoized Smart Playlists: 0ms on Tracks/Folders/Artists!
    late final List<AudioSmartPlaylist> smartPlaylists;
    if (!needsSmartPlaylists) {
      smartPlaylists = const <AudioSmartPlaylist>[];
    } else {
      if (!identical(_memoSmartSrc, libraryFilteredTracks) ||
          !identical(_memoSmartStats, listeningStats) ||
          !identical(_memoSmartHist, _audioHistoryByUri)) {
        _memoSmartSrc = libraryFilteredTracks;
        _memoSmartStats = listeningStats;
        _memoSmartHist = _audioHistoryByUri;
        _memoSmartPlaylists = AudioSmartPlaylistsBuilder.build(
          tracks: libraryFilteredTracks,
          stats: listeningStats,
          historyByUri: _audioHistoryByUri,
        );
      }
      smartPlaylists = _memoSmartPlaylists;
    }

    // 6. LAZY & Memoized Folder Groups: 0ms on Tracks/Artists/Playlists!
    final needsFolderGroups =
        effectiveActiveTab == AudioSectionTabId.folders ||
            _selectedFolderId != null;
    late final List<_AudioFolderGroup> folderGroups;
    if (!needsFolderGroups) {
      folderGroups = const <_AudioFolderGroup>[];
    } else {
      final localeKey = l10n.localeName;
      if (!identical(_memoFolderSrc, visibleTracks) ||
          !identical(
            _memoFolderOverrides,
            customization.folderDisplayNameOverrides,
          ) ||
          _memoFolderLocale != localeKey) {
        _memoFolderSrc = visibleTracks;
        _memoFolderOverrides = customization.folderDisplayNameOverrides;
        _memoFolderLocale = localeKey;
        _memoFolderGroups =
            _buildFolderGroups(visibleTracks, l10n, customization);
      }
      folderGroups = _memoFolderGroups;
    }

    final playlistViews =
        (effectiveActiveTab == AudioSectionTabId.playlists ||
                _selectedPlaylistId != null)
            ? _buildAudioPlaylists(effectiveTracks)
            : const <_AudioPlaylistView>[];

    // 7. Memoized Favorites
    if (!identical(_memoFavSrc, visibleTracks) ||
        !identical(_memoFavMeta, audioMeta) ||
        _memoFavCatId != effectiveFavCatId) {
      _memoFavSrc = visibleTracks;
      _memoFavMeta = audioMeta;
      _memoFavCatId = effectiveFavCatId;
      _memoAllFavorites = AudioFavoritesView.resolveFavorites(
        visibleTracks,
        audioMeta,
      );
      _memoFilteredFavorites = effectiveFavCatId == null
          ? _memoAllFavorites
          : AudioFavoritesView.resolveFavorites(
              visibleTracks,
              audioMeta,
              categoryId: effectiveFavCatId,
            );
    }
    final allFavoriteTracks = _memoAllFavorites;
    final filteredFavoriteTracks = _memoFilteredFavorites;

    final _AudioFolderGroup? activeFolder = _selectedFolderId == null
        ? null
        : folderGroups.cast<_AudioFolderGroup?>().firstWhere(
              (g) => g?.folderId == _selectedFolderId,
              orElse: () => null,
            );
    final _AudioPlaylistView? activePlaylist = _selectedPlaylistId == null
        ? null
        : playlistViews.cast<_AudioPlaylistView?>().firstWhere(
              (p) => p?.playlist.id == _selectedPlaylistId,
              orElse: () => null,
            );
    final AudioSmartPlaylist? activeSmartPlaylist =
        _selectedSmartPlaylistKind == null
            ? null
            : AudioSmartPlaylistsBuilder.findByKind(
                smartPlaylists,
                _selectedSmartPlaylistKind!,
              );

    AudioArtistGroup? activeArtistGroup;
    if (effectiveActiveTab == AudioSectionTabId.artists &&
        _selectedArtistName != null) {
      for (final g in tagIndex.artists) {
        if (g.name.toLowerCase() == _selectedArtistName!.toLowerCase()) {
          activeArtistGroup = g;
          break;
        }
      }
    }
    AudioAlbumGroup? activeAlbumGroup;
    if (effectiveActiveTab == AudioSectionTabId.albums &&
        _selectedAlbumName != null) {
      for (final g in tagIndex.albums) {
        if (g.name.toLowerCase() == _selectedAlbumName!.toLowerCase()) {
          activeAlbumGroup = g;
          break;
        }
      }
    }
    AudioGenreGroup? activeGenreGroup;
    if (effectiveActiveTab == AudioSectionTabId.genres &&
        _selectedGenreName != null) {
      for (final g in tagIndex.genres) {
        if (g.name.toLowerCase() == _selectedGenreName!.toLowerCase()) {
          activeGenreGroup = g;
          break;
        }
      }
    }

    final bool hasSelfHeadedDetail = activeSmartPlaylist != null ||
        activeArtistGroup != null ||
        activeAlbumGroup != null ||
        activeGenreGroup != null;
    final bool hasAnyDetail = _viewingFavorites ||
        activeFolder != null ||
        activePlaylist != null ||
        hasSelfHeadedDetail;

    List<AudioItem> resolveActiveSelectionList() {
      if (_viewingFavorites ||
          effectiveActiveTab == AudioSectionTabId.favorites) {
        return filteredFavoriteTracks;
      }
      if (activeSmartPlaylist != null) return activeSmartPlaylist.tracks;
      if (activeFolder != null) return activeFolder.tracks;
      if (activePlaylist != null) return activePlaylist.tracks;
      if (activeArtistGroup != null) return activeArtistGroup.tracks;
      if (activeAlbumGroup != null) return activeAlbumGroup.tracks;
      if (activeGenreGroup != null) return activeGenreGroup.tracks;
      if (effectiveActiveTab == AudioSectionTabId.folders &&
          customization.audioFoldersHierarchical) {
        final root = FolderTreeBuilder.build(
          const [],
          audioTracks: visibleTracks,
        );
        final current =
            FolderTreeBuilder.findNodeByPath(root, _folderTreeSegments.value);
        return current.directAudios.isNotEmpty
            ? current.directAudios
            : current.allAudiosRecursive;
      }
      return visibleTracks;
    }

    return ListenableBuilder(
      listenable: _selectionCtrl,
      builder: (context, _) {
        final inSelection = _selectionCtrl.isSelectionMode;
        // Lazily compute selection candidates ONLY while in selection mode so
        // normal browsing (especially Hierarchical Tree mode) never rebuilds
        // FolderTreeBuilder across 2,796 tracks on every widget build.
        final activeSelectionList =
            inSelection ? resolveActiveSelectionList() : const <AudioItem>[];

        final effectiveCollapsed = _isHeaderCollapsed &&
            !inSelection &&
            !hasAnyDetail &&
            _query.trim().isEmpty &&
            !_isLoading &&
            _hasPermission;
        final disableAnim = MediaQuery.disableAnimationsOf(context);

        final screenBody = ColoredBox(
          color: oh.background,
          child: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                Column(
                  children: [
                    // Selection Top Bar OR Detail Header OR Auto-Collapsing Compact Header + Search
                    if (inSelection)
                      _AudioSelectionTopBar(
                        controller: _selectionCtrl,
                        totalVisibleCount: activeSelectionList.length,
                        onClose: _selectionCtrl.exit,
                        onSelectAll: () => _selectionCtrl.selectAll(
                          activeSelectionList.map((t) => t.contentUri),
                        ),
                        onDeselectAll: _selectionCtrl.deselectAll,
                        onInvertSelection: () => _selectionCtrl.invertSelection(
                          activeSelectionList.map((t) => t.contentUri),
                        ),
                      )
                    else if (hasAnyDetail && !hasSelfHeadedDetail)
                      _buildHeader(
                        context: context,
                        l10n: l10n,
                        accent: accent,
                        audioState: audioState,
                        visibleCount: visibleTracks.length,
                        activeFolder: activeFolder,
                        activePlaylist: activePlaylist,
                        viewingFavorites: _viewingFavorites,
                        favoritesCount: filteredFavoriteTracks.length,
                      )
                    else if (!hasSelfHeadedDetail)
                      RepaintBoundary(
                        child: ClipRect(
                          child: AnimatedAlign(
                            key: const ValueKey('audio_collapsible_top_chrome'),
                            alignment: Alignment.topCenter,
                            heightFactor: effectiveCollapsed ? 0.0 : 1.0,
                            duration: disableAnim
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            child: ExcludeSemantics(
                              excluding: effectiveCollapsed,
                              child: IgnorePointer(
                                ignoring: effectiveCollapsed,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildHeader(
                                      context: context,
                                      l10n: l10n,
                                      accent: accent,
                                      audioState: audioState,
                                      visibleCount: visibleTracks.length,
                                      activeFolder: activeFolder,
                                      activePlaylist: activePlaylist,
                                      viewingFavorites: _viewingFavorites,
                                      favoritesCount:
                                          filteredFavoriteTracks.length,
                                    ),
                                    if (!_isLoading &&
                                        _hasPermission &&
                                        !hasAnyDetail)
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          6,
                                        ),
                                        child: Semantics(
                                          textField: true,
                                          label: l10n.audioSearchHint,
                                          child: SizedBox(
                                            height: 40,
                                            child: TextField(
                                              controller: _searchCtrl,
                                              onChanged: (v) => setState(() {
                                                _query = v;
                                                if (v.trim().isNotEmpty) {
                                                  _isHeaderCollapsed = false;
                                                }
                                              }),
                                              style: TextStyle(
                                                color: oh.textPrimary,
                                                fontSize: 13.5,
                                              ),
                                              decoration: InputDecoration(
                                                isDense: true,
                                                hintText: l10n.audioSearchHint,
                                                hintStyle: TextStyle(
                                                  color: oh.textMuted,
                                                  fontSize: 13,
                                                ),
                                                prefixIcon: Icon(
                                                  Icons.search_rounded,
                                                  color: oh.textSecondary,
                                                  size: 19,
                                                ),
                                                prefixIconConstraints:
                                                    const BoxConstraints(
                                                  minWidth: 38,
                                                  minHeight: 38,
                                                ),
                                                suffixIcon: _query.isNotEmpty
                                                    ? IconButton(
                                                        visualDensity:
                                                            VisualDensity
                                                                .compact,
                                                        tooltip: l10n.abClear,
                                                        icon: Icon(
                                                          Icons.close_rounded,
                                                          size: 17,
                                                          color:
                                                              oh.textSecondary,
                                                        ),
                                                        onPressed: () {
                                                          _searchCtrl.clear();
                                                          setState(
                                                            () => _query = '',
                                                          );
                                                        },
                                                      )
                                                    : null,
                                                filled: true,
                                                fillColor: oh.surfaceCard,
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                  vertical: 9,
                                                  horizontal: 12,
                                                ),
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: BorderSide(
                                                    color: oh.borderHairline,
                                                  ),
                                                ),
                                                enabledBorder:
                                                    OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  borderSide: BorderSide(
                                                    color: oh.borderHairline,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    if (_isLoading)
                      const Expanded(
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (!_hasPermission)
                      _buildPermissionView(context, l10n, accent)
                    else ...[
                      // Single Horizontally Scrollable Customizable Tab Row (always pinned)
                      if (!hasAnyDetail)
                        RepaintBoundary(
                          child: SizedBox(
                            height: 44,
                            child: SingleChildScrollView(
                              key: const ValueKey('audio_tabs_scroll_bar'),
                              controller: _tabsScrollCtrl,
                              scrollDirection: Axis.horizontal,
                              padding:
                                  const EdgeInsets.fromLTRB(16, 2, 16, 6),
                              child: Row(
                                children: [
                                  for (var i = 0;
                                      i < visibleTabs.length;
                                      i++) ...[
                                    if (i > 0) const SizedBox(width: 6),
                                    KeyedSubtree(
                                      key: _tabChipItemKeys[visibleTabs[i]],
                                      child: _AudioTabChip(
                                        key: ValueKey(
                                          'audio_tab_${visibleTabs[i].key}',
                                        ),
                                        label: AudioTabsCustomizeSheet
                                            .labelForTab(
                                          visibleTabs[i],
                                          l10n,
                                        ),
                                        selected: effectiveActiveTab ==
                                            visibleTabs[i],
                                        accent: accent,
                                        onTap: () =>
                                            _selectAudioTab(visibleTabs[i]),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),

                      // Active Tab / Detail Content (wrapped in scroll-direction detector)
                      Expanded(
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (notification) =>
                              _handleBodyScrollNotification(
                            notification,
                            inSelection: inSelection,
                            hasAnyDetail: hasAnyDetail,
                          ),
                          child: _buildBodyContent(
                            context: context,
                            l10n: l10n,
                            accent: accent,
                            activeTab: effectiveActiveTab,
                            customization: customization,
                            audioState: audioState,
                            audioNotifier: audioNotifier,
                            visibleTracks: visibleTracks,
                            tagIndex: tagIndex,
                            smartPlaylists: smartPlaylists,
                            activeSmartPlaylist: activeSmartPlaylist,
                            folderGroups: folderGroups,
                            playlistViews: playlistViews,
                            activeFolder: activeFolder,
                            activePlaylist: activePlaylist,
                            inSelection: inSelection,
                            audioMeta: audioMeta,
                            favoriteCategories: favoriteCategories,
                            allFavoriteTracks: allFavoriteTracks,
                            filteredFavoriteTracks: filteredFavoriteTracks,
                            selectedFavoriteCategoryId: effectiveFavCatId,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),

                // Standalone Selection Bottom Action Bar when mounted outside OHMainShell
                if (!isExternallyHosted && inSelection)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 10,
                    child: SafeArea(
                      top: false,
                      child: _buildAudioSelectionBottomBar(context),
                    ),
                  ),

                // When hosted inside OHMainShell, the persistent GlobalAudioMiniBar
                // is rendered once at the shell level above the bottom nav bar.
                // When mounted standalone outside OHMainShell, reuse the exact
                // same GlobalAudioMiniBar widget with zero duplication.
                if (!isExternallyHosted)
                  Positioned(
                    left: GlobalAudioMiniBarLayout.miniBarHorizontalInset(
                      NavBarStyle.floatingPill,
                      standalone: true,
                    ),
                    right: GlobalAudioMiniBarLayout.miniBarHorizontalInset(
                      NavBarStyle.floatingPill,
                      standalone: true,
                    ),
                    bottom: GlobalAudioMiniBarLayout.miniBarBottomOffset(
                      NavBarStyle.floatingPill,
                      standalone: true,
                    ),
                    child: SafeArea(
                      top: false,
                      child: GlobalAudioMiniBar(
                        visible: !inSelection,
                        standalone: true,
                        engineFactory: widget.engineFactory,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        // When hosted inside OHMainShell, OHMainShell owns the sole PopScope
        // and delegates to `_handleHardwareBack` via `shellBackRegistryProvider`.
        // Standalone mounts keep a single PopScope for local back navigation.
        if (isExternallyHosted) {
          return screenBody;
        }
        return PopScope(
          canPop: !inSelection &&
              !hasAnyDetail &&
              !(effectiveActiveTab == AudioSectionTabId.folders &&
                  customization.audioFoldersHierarchical &&
                  _folderTreeSegments.value.isNotEmpty),
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _handleHardwareBack();
            }
          },
          child: screenBody,
        );
      },
    );
  }

  bool _handleBodyScrollNotification(
    ScrollNotification notification, {
    required bool inSelection,
    required bool hasAnyDetail,
  }) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (inSelection || hasAnyDetail || _query.trim().isNotEmpty) {
      if (_isHeaderCollapsed) {
        _headerScrollDelta = 0.0;
        setState(() => _isHeaderCollapsed = false);
      }
      return false;
    }
    final pixels = notification.metrics.pixels;
    if (pixels <= 14.0) {
      _headerScrollDelta = 0.0;
      if (_isHeaderCollapsed) {
        setState(() => _isHeaderCollapsed = false);
      }
      return false;
    }
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0.0;
      if (delta.abs() < 0.5) return false;
      if ((delta > 0 && _headerScrollDelta < 0) ||
          (delta < 0 && _headerScrollDelta > 0)) {
        _headerScrollDelta = 0.0;
      }
      _headerScrollDelta += delta;
      if (_headerScrollDelta > 28.0 && pixels > 32.0 && !_isHeaderCollapsed) {
        _headerScrollDelta = 0.0;
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() => _isHeaderCollapsed = true);
      } else if (_headerScrollDelta < -20.0 && _isHeaderCollapsed) {
        _headerScrollDelta = 0.0;
        setState(() => _isHeaderCollapsed = false);
      }
    }
    return false;
  }

  Future<void> _openSortSheet() async {
    final next = await showMediaSortSheet(
      context,
      current: _sortConfig,
      fields: const [
        MediaSortField.name,
        MediaSortField.dateModified,
        MediaSortField.dateAdded,
        MediaSortField.size,
        MediaSortField.mediaType,
        MediaSortField.duration,
        MediaSortField.recentlyPlayed,
      ],
    );
    if (next != null && mounted) {
      setState(() {
        _sortConfig = next;
        _hasUserSelectedSort = true;
      });
      unawaited(_persistSort(next));
    }
  }

  void _selectAudioTab(AudioSectionTabId tab) {
    setState(() {
      _activeTab = tab;
      _isHeaderCollapsed = false;
      _headerScrollDelta = 0.0;
      _viewingFavorites = false;
      _selectedFolderId = null;
      _selectedPlaylistId = null;
      _selectedSmartPlaylistKind = null;
      _selectedArtistName = null;
      _selectedAlbumName = null;
      _selectedGenreName = null;
      _selectionCtrl.exit();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chipCtx = _tabChipItemKeys[tab]?.currentContext;
      if (chipCtx != null) {
        final disableAnim = MediaQuery.disableAnimationsOf(context);
        Scrollable.ensureVisible(
          chipCtx,
          alignment: 0.5,
          duration:
              disableAnim ? Duration.zero : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Widget _buildHeader({
    required BuildContext context,
    required AppLocalizations l10n,
    required Color accent,
    required _AudioPlaybackUiSlice audioState,
    required int visibleCount,
    required _AudioFolderGroup? activeFolder,
    required _AudioPlaylistView? activePlaylist,
    required bool viewingFavorites,
    required int favoritesCount,
  }) {
    final oh = context.ohColors;
    final isDetail =
        viewingFavorites || activeFolder != null || activePlaylist != null;
    final headerTitle = viewingFavorites
        ? l10n.playlistFavoritesTitle
        : (activeFolder != null
            ? activeFolder.folderName
            : (activePlaylist != null
                ? activePlaylist.playlist.name
                : l10n.audioSectionTitle));
    final badgeCount = viewingFavorites
        ? favoritesCount
        : (activeFolder?.tracks.length ??
            activePlaylist?.tracks.length ??
            visibleCount);
    const headerBtnConstraints = BoxConstraints(
      minWidth: 40,
      minHeight: 44,
    );
    final showIdleQueueBtn = audioState.activeTrackUri == null &&
        (audioState.queueLength > 0 || audioState.queuesLength > 1);
    final queueBadgeText = audioState.queueLength > 99
        ? '99+'
        : '${audioState.queueLength}';

    final countBadge = Container(
      key: const ValueKey('audio_header_count_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        Formatters.ltrIsolate('$badgeCount'),
        style: TextStyle(
          color: accent,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    final actionButtons = <Widget>[
      if (showIdleQueueBtn)
        IconButton(
          tooltip: l10n.audioQueueTitle,
          visualDensity: VisualDensity.compact,
          constraints: headerBtnConstraints,
          padding: EdgeInsets.zero,
          onPressed: () => AudioQueueSheet.show(
            context,
            engineFactory: widget.engineFactory,
          ),
          icon: Badge(
            label: Text(Formatters.ltrIsolate(queueBadgeText)),
            backgroundColor: accent,
            textColor: OHTheme.contrastSafeOnColor(accent),
            child: Icon(
              Icons.queue_music_rounded,
              color: oh.textPrimary,
              size: 20,
            ),
          ),
        ),
      if (!isDetail) ...[
        IconButton(
          key: const ValueKey('audio_header_stats_btn'),
          visualDensity: VisualDensity.compact,
          constraints: headerBtnConstraints,
          padding: EdgeInsets.zero,
          tooltip: l10n.watchStatsTabAudio,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const WatchStatsScreen(initialTabIndex: 1),
            ),
          ),
          icon: Icon(
            Icons.bar_chart_rounded,
            color: oh.textSecondary,
            size: 20,
          ),
        ),
        IconButton(
          key: const ValueKey('audio_customize_tabs_btn'),
          visualDensity: VisualDensity.compact,
          constraints: headerBtnConstraints,
          padding: EdgeInsets.zero,
          tooltip: l10n.audioCustomizeTabsTitle,
          onPressed: () => AudioTabsCustomizeSheet.show(
            context,
            onNotificationActionsChanged: () => ref
                .read(audioPlaybackProvider.notifier)
                .syncNotificationAndWidget(),
          ),
          icon: Icon(
            Icons.tune_rounded,
            color: oh.textSecondary,
            size: 20,
          ),
        ),
        PopupMenuButton<String>(
          key: const ValueKey('audio_header_more_btn'),
          tooltip: l10n.actionMore,
          constraints: headerBtnConstraints,
          padding: EdgeInsets.zero,
          color: oh.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: oh.borderHairline),
          ),
          icon: Icon(
            Icons.more_horiz_rounded,
            color: oh.textSecondary,
            size: 20,
          ),
          onSelected: (value) {
            if (value == 'sort') {
              unawaited(_openSortSheet());
            } else if (value == 'manage_folders') {
              _showManageAudioFoldersSheet();
            } else if (value == 'refresh') {
              _checkAndLoad();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem<String>(
              value: 'sort',
              child: Row(
                children: [
                  Icon(
                    Icons.sort_rounded,
                    color: _hasUserSelectedSort ? accent : oh.textSecondary,
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.librarySortTitle,
                    style: TextStyle(color: oh.textPrimary),
                  ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'manage_folders',
              child: Row(
                children: [
                  Icon(
                    Icons.folder_special_outlined,
                    color: accent,
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.audioManageFolders,
                    style: TextStyle(color: oh.textPrimary),
                  ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'refresh',
              child: Row(
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    color: oh.textSecondary,
                    size: 19,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.extStorageRefresh,
                    style: TextStyle(color: oh.textPrimary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, isDetail ? 16 : 8, 6),
      child: Row(
        children: [
          if (isDetail)
            IconButton(
              key: const ValueKey('audio_detail_back_btn'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => setState(() {
                _isHeaderCollapsed = false;
                _headerScrollDelta = 0.0;
                _viewingFavorites = false;
                _selectedFavoriteCategoryId = null;
                _selectedFolderId = null;
                _selectedPlaylistId = null;
                _selectionCtrl.exit();
              }),
              icon: Icon(
                Icons.arrow_back_rounded,
                color: oh.textPrimary,
              ),
            ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    headerTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: oh.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                countBadge,
              ],
            ),
          ),
          ...actionButtons,
        ],
      ),
    );
  }

  Widget _buildPermissionView(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
  ) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.headphones_rounded, color: accent, size: 48),
            const SizedBox(height: 12),
            Text(
              l10n.audioPermissionTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.audioPermissionSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.ohColors.textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: OHTheme.contrastSafeOnColor(accent),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _requestPermission,
              child: Text(
                l10n.audioPermissionGrantBtn,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBodyContent({
    required BuildContext context,
    required AppLocalizations l10n,
    required Color accent,
    required AudioSectionTabId activeTab,
    required AudioCustomizationState customization,
    required _AudioPlaybackUiSlice audioState,
    required AudioPlaybackNotifier audioNotifier,
    required List<AudioItem> visibleTracks,
    required AudioTagIndex tagIndex,
    required List<AudioSmartPlaylist> smartPlaylists,
    required AudioSmartPlaylist? activeSmartPlaylist,
    required List<_AudioFolderGroup> folderGroups,
    required List<_AudioPlaylistView> playlistViews,
    required _AudioFolderGroup? activeFolder,
    required _AudioPlaylistView? activePlaylist,
    required bool inSelection,
    required Map<String, AudioExtraMeta> audioMeta,
    required List<AudioFavoriteCategory> favoriteCategories,
    required List<AudioItem> allFavoriteTracks,
    required List<AudioItem> filteredFavoriteTracks,
    required String? selectedFavoriteCategoryId,
  }) {
    final oh = context.ohColors;
    final bottomPad = GlobalAudioMiniBarLayout.scrollBottomClearance(
      context,
      hasActiveAudio: audioState.activeTrackUri != null,
      baseClearance: 116.0,
    );

    void onPlayTracks(List<AudioItem> tracks, int startIndex) {
      if (tracks.isEmpty) return;
      final idx = startIndex.clamp(0, tracks.length - 1);
      unawaited(
        audioNotifier.playTrack(
          tracks[idx],
          engineFactory: widget.engineFactory,
          queue: tracks,
          startIndex: idx,
        ),
      );
    }

    void onShuffleTracks(List<AudioItem> tracks) {
      if (tracks.isEmpty) return;
      unawaited(
        audioNotifier.playShuffled(
          tracks,
          engineFactory: widget.engineFactory,
        ),
      );
    }

    void onToggleFavoriteTrack(AudioItem track) {
      ref
          .read(extendedMetadataProvider.notifier)
          .toggleAudioFavorite(track.contentUri);
    }

    void onTrackLongPress(AudioItem track) {
      if (!inSelection) {
        _selectionCtrl.enterWith(track.contentUri);
      } else {
        _selectionCtrl.toggle(track.contentUri);
      }
    }

    void onTrackMenu(AudioItem track, List<AudioItem> list, int index) {
      _openTrackActionsSheet(
        track,
        list,
        index,
        audioMeta[track.contentUri]?.isFavorite == true,
      );
    }

    void onOpenCustomizeSheet() {
      AudioTabsCustomizeSheet.show(
        context,
        onNotificationActionsChanged: () =>
            audioNotifier.syncNotificationAndWidget(),
      );
    }

    // 0. Audio Favorites Detail View (from Pinned Favorites Card OR Favorites Tab)
    if (_viewingFavorites || activeTab == AudioSectionTabId.favorites) {
      return AudioFavoritesView(
        allFavoriteTracks: allFavoriteTracks,
        filteredTracks: filteredFavoriteTracks,
        audioMeta: audioMeta,
        categories: favoriteCategories,
        selectedCategoryId: selectedFavoriteCategoryId,
        onSelectCategory: (catId) =>
            setState(() => _selectedFavoriteCategoryId = catId),
        onPlayAll: () {
          if (filteredFavoriteTracks.isEmpty) return;
          unawaited(
            audioNotifier.playTrack(
              filteredFavoriteTracks.first,
              engineFactory: widget.engineFactory,
              queue: filteredFavoriteTracks,
              startIndex: 0,
            ),
          );
        },
        onShuffleAll: () => unawaited(
          audioNotifier.playShuffled(
            filteredFavoriteTracks,
            engineFactory: widget.engineFactory,
          ),
        ),
        onSortTap: _openSortSheet,
        sortActive: _hasUserSelectedSort,
        onRefresh: _checkAndLoad,
        bottomPad: bottomPad,
        trackBuilder: (ctx, track, list, idx) => _buildTrackCard(
          context: ctx,
          l10n: l10n,
          accent: accent,
          track: track,
          tracks: list,
          index: idx,
          audioState: audioState,
          audioNotifier: audioNotifier,
          inSelection: inSelection,
          isFavorite: audioMeta[track.contentUri]?.isFavorite == true,
        ),
      );
    }

    // 0b. Smart Playlist Drill-Down Detail View
    if (activeSmartPlaylist != null) {
      return AudioSmartPlaylistDetailView(
        playlist: activeSmartPlaylist,
        onBack: () => setState(() {
          _selectedSmartPlaylistKind = null;
          _selectionCtrl.exit();
        }),
        onPlayTracks: onPlayTracks,
        onShuffleTracks: onShuffleTracks,
        onAddAllToQueue: (tracks) {
          for (final t in tracks) {
            audioNotifier.addToQueue(t);
          }
          if (mounted && tracks.isNotEmpty) {
            showOhSnackBar(context, l10n.audioAddedToQueue);
          }
        },
        onSaveAsPlaylist: _saveSmartPlaylistAsRegular,
        onPinShortcut: (pl) => _pinAudioShortcut(
          shortcutId: 'audio_smart_${pl.kind.key}',
          label: AudioSmartPlaylistsSection.titleForKind(pl.kind, l10n),
          targetType: 'smart_playlist',
          targetId: pl.kind.key,
        ),
        activeTrackUri: audioState.activeTrackUri,
        isPlaying: audioState.isPlaying,
        audioMeta: audioMeta,
        onToggleFavorite: onToggleFavoriteTrack,
        onTrackMenu: onTrackMenu,
        isSelectionMode: inSelection,
        selectedUris: _selectionCtrl.selectedIds,
        onTrackLongPress: onTrackLongPress,
        onTrackSelectionToggle: (t) => _selectionCtrl.toggle(t.contentUri),
        bottomPad: bottomPad,
      );
    }

    // 1. Audio Folder Detail View (with Play All + Shuffle All + Sort bar)
    if (activeFolder != null) {
      final folderTracks = activeFolder.tracks;
      return Column(
        children: [
          if (folderTracks.isNotEmpty)
            AudioQuickPlayBar(
              playAllKey: const ValueKey('audio_folder_play_all_btn'),
              shuffleAllKey: const ValueKey('audio_folder_shuffle_all_btn'),
              sortKey: const ValueKey('audio_folder_sort_btn'),
              enabled: true,
              onPlayAll: () => audioNotifier.playTrack(
                folderTracks.first,
                engineFactory: widget.engineFactory,
                queue: folderTracks,
                startIndex: 0,
              ),
              onShuffleAll: () => audioNotifier.playShuffled(
                folderTracks,
                engineFactory: widget.engineFactory,
              ),
              onSortTap: _openSortSheet,
              sortActive: _hasUserSelectedSort,
            ),
          Expanded(
            child: _buildTrackList(
              context: context,
              l10n: l10n,
              accent: accent,
              tracks: folderTracks,
              audioState: audioState,
              audioNotifier: audioNotifier,
              inSelection: inSelection,
              bottomPad: bottomPad,
              audioMeta: audioMeta,
            ),
          ),
        ],
      );
    }

    // 2. Audio Playlist Detail View (Reorderable + Play All + Shuffle)
    if (activePlaylist != null) {
      final pl = activePlaylist.playlist;
      final tracks = activePlaylist.tracks;
      return Column(
        children: [
          AudioQuickPlayBar(
            playAllKey: const ValueKey('audio_playlist_play_all_btn'),
            shuffleAllKey: const ValueKey('audio_playlist_shuffle_all_btn'),
            enabled: tracks.isNotEmpty,
            onPlayAll: () => audioNotifier.playTrack(
              tracks.first,
              engineFactory: widget.engineFactory,
              queue: tracks,
              startIndex: 0,
            ),
            onShuffleAll: () => _playAudioPlaylistShuffled(tracks),
          ),
          Expanded(
            child: tracks.isEmpty
                ? Center(
                    child: Text(
                      l10n.playlistItemsEmpty,
                      style: TextStyle(color: oh.textSecondary),
                    ),
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
                    itemCount: tracks.length,
                    proxyDecorator: (child, index, animation) {
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (ctx, child) {
                          final t = Curves.easeOut.transform(animation.value);
                          final scale = 1.0 + (0.02 * t);
                          return Transform.scale(
                            scale: scale,
                            child: Material(
                              color: Colors.transparent,
                              elevation: 0,
                              borderRadius: BorderRadius.circular(14),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.55 * t),
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.30 * t,
                                      ),
                                      blurRadius: 16 * t,
                                      offset: Offset(0, 6 * t),
                                    ),
                                  ],
                                ),
                                child: child,
                              ),
                            ),
                          );
                        },
                        child: child,
                      );
                    },
                    onReorderItem: (oldIndex, newIndex) {
                      unawaited(
                        ref.read(dataStoreProvider).reorderPlaylistItem(
                              pl.id,
                              oldIndex,
                              newIndex,
                            ),
                      );
                    },
                    itemBuilder: (ctx, idx) {
                      final track = tracks[idx];
                      return Padding(
                        key: ValueKey(track.contentUri),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _buildTrackCard(
                          context: ctx,
                          l10n: l10n,
                          accent: accent,
                          track: track,
                          tracks: tracks,
                          index: idx,
                          audioState: audioState,
                          audioNotifier: audioNotifier,
                          inSelection: inSelection,
                          isFavorite:
                              audioMeta[track.contentUri]?.isFavorite == true,
                          playlistForRemoval: pl,
                          dragIndex: idx,
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    }

    // 3. Audio Folders Tab (Flat vs Hierarchical Tree toggle + Pinned Favorites Card)
    if (activeTab == AudioSectionTabId.folders) {
      final pinnedFavoritesCard = AudioPinnedFavoritesCard(
        trackCount: allFavoriteTracks.length,
        categoryCount: favoriteCategories.length,
        onTap: () => setState(() {
          _viewingFavorites = true;
          _selectedFolderId = null;
          _selectedPlaylistId = null;
          _selectionCtrl.exit();
        }),
        onPlay: allFavoriteTracks.isEmpty
            ? null
            : () => audioNotifier.playTrack(
                  allFavoriteTracks.first,
                  engineFactory: widget.engineFactory,
                  queue: allFavoriteTracks,
                  startIndex: 0,
                ),
        onShuffle: allFavoriteTracks.isEmpty
            ? null
            : () => audioNotifier.playShuffled(
                  allFavoriteTracks,
                  engineFactory: widget.engineFactory,
                ),
      );

      final folderModeToggle = Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: oh.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: oh.borderHairline),
          ),
          child: Row(
            children: [
              Expanded(
                child: _FolderModeSegmentBtn(
                  key: const ValueKey('audio_folders_flat_toggle'),
                  icon: Icons.view_list_rounded,
                  label: l10n.audioFoldersFlatView,
                  selected: !customization.audioFoldersHierarchical,
                  accent: accent,
                  onTap: () => ref
                      .read(audioCustomizationProvider.notifier)
                      .setAudioFoldersHierarchical(false),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _FolderModeSegmentBtn(
                  key: const ValueKey('audio_folders_tree_toggle'),
                  icon: Icons.account_tree_rounded,
                  label: l10n.audioFoldersTreeView,
                  selected: customization.audioFoldersHierarchical,
                  accent: accent,
                  onTap: () => ref
                      .read(audioCustomizationProvider.notifier)
                      .setAudioFoldersHierarchical(true),
                ),
              ),
            ],
          ),
        ),
      );

      if (customization.audioFoldersHierarchical) {
        return Column(
          children: [
            folderModeToggle,
            Expanded(
              child: AudioFolderTreeView(
                tracks: visibleTracks,
                pinnedHeader: pinnedFavoritesCard,
                folderDisplayNameOverrides:
                    customization.folderDisplayNameOverrides,
                segmentsNotifier: _folderTreeSegments,
                onNavigateFolder: () {
                  if (_selectionCtrl.isSelectionMode) {
                    _selectionCtrl.exit();
                  }
                },
                onPlayTracks: onPlayTracks,
                onShuffleTracks: onShuffleTracks,
                onRenameFolder: (node) => unawaited(
                  _renameAudioFolder(
                    folderKey: node.fullPath,
                    folderPath: _resolveTreeNodeDiskPath(node),
                    currentName: _displayNameForTreeNode(node, customization),
                    folderId: node.directAudios.isNotEmpty
                        ? node.directAudios.first.folderId
                        : node.folderSummary?.folderId,
                  ),
                ),
                onPinFolderShortcut: (node) => unawaited(
                  _pinAudioShortcut(
                    shortcutId:
                        'audio_folder_tree_${node.fullPath.hashCode.abs()}',
                    label: _displayNameForTreeNode(node, customization),
                    targetType: 'folder',
                    targetId: node.fullPath,
                  ),
                ),
                activeTrackUri: audioState.activeTrackUri,
                isPlaying: audioState.isPlaying,
                audioMeta: audioMeta,
                onToggleFavorite: onToggleFavoriteTrack,
                onTrackMenu: onTrackMenu,
                isSelectionMode: inSelection,
                selectedUris: _selectionCtrl.selectedIds,
                onTrackLongPress: onTrackLongPress,
                onTrackSelectionToggle: (t) =>
                    _selectionCtrl.toggle(t.contentUri),
                onRefresh: _checkAndLoad,
                bottomPad: bottomPad,
              ),
            ),
          ],
        );
      }

      if (folderGroups.isEmpty) {
        return Column(
          children: [
            folderModeToggle,
            Expanded(
              child: RefreshIndicator(
                color: accent,
                backgroundColor: oh.surfaceCard,
                onRefresh: _checkAndLoad,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
                  children: [
                    pinnedFavoritesCard,
                    const SizedBox(height: 24),
                    _buildEmptyState(context, l10n),
                  ],
                ),
              ),
            ),
          ],
        );
      }

      return Column(
        children: [
          folderModeToggle,
          Expanded(
            child: RefreshIndicator(
              color: accent,
              backgroundColor: oh.surfaceCard,
              onRefresh: _checkAndLoad,
              child: ListView.separated(
                addAutomaticKeepAlives: false,
                scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
                itemCount: folderGroups.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (ctx, idx) {
                  if (idx == 0) {
                    return pinnedFavoritesCard;
                  }
                  final group = folderGroups[idx - 1];
                  final folderCfg =
                      _folderConfigFor(group.folderId, group.folderPath);
                  final customSpeed = folderCfg?.customSpeed;
                  return Material(
                    color: oh.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: oh.borderHairline),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          setState(() => _selectedFolderId = group.folderId),
                      child: Padding(
                        padding:
                            const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.folder_rounded, color: accent),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          group.folderName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: oh.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (customSpeed != null) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          key: ValueKey(
                                            'folder_speed_badge_${group.folderId}',
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                accent.withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(50),
                                            border: Border.all(
                                              color: accent.withValues(
                                                alpha: 0.4,
                                              ),
                                            ),
                                          ),
                                          child: Directionality(
                                            textDirection: TextDirection.ltr,
                                            child: Text(
                                              AudioSpeedPitchSheet
                                                  .formatPresetLabel(
                                                customSpeed,
                                              ),
                                              style: TextStyle(
                                                color: accent,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${l10n.audioTracksCountPlural(group.tracks.length)} · ${Formatters.formatFileSize(group.totalSizeBytes)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: oh.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: ValueKey('folder_speed_btn_${group.folderId}'),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              tooltip: l10n.audioFolderSpeedSetBtn,
                              onPressed: () => _showFolderSpeedPicker(
                                folderId: group.folderId,
                                folderName: group.folderName,
                                folderPath: group.folderPath,
                                currentSpeed: customSpeed,
                              ),
                              icon: Icon(
                                Icons.speed_rounded,
                                size: 19,
                                color: customSpeed != null
                                    ? accent
                                    : oh.textSecondary,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              tooltip: l10n.playlistPlayAll,
                              onPressed: () => audioNotifier.playTrack(
                                group.tracks.first,
                                engineFactory: widget.engineFactory,
                                queue: group.tracks,
                                startIndex: 0,
                              ),
                              icon: Icon(
                                Icons.play_arrow_rounded,
                                color: accent,
                                size: 22,
                              ),
                            ),
                            PopupMenuButton<String>(
                              key: ValueKey(
                                'audio_flat_folder_menu_${group.folderId}',
                              ),
                              tooltip: l10n.actionMore,
                              color: oh.surfaceElevated,
                              padding: EdgeInsets.zero,
                              iconSize: 19,
                              icon: Icon(
                                Icons.more_vert_rounded,
                                color: oh.textSecondary,
                              ),
                              onSelected: (act) {
                                switch (act) {
                                  case 'shuffle':
                                    onShuffleTracks(group.tracks);
                                  case 'rename':
                                    unawaited(
                                      _renameAudioFolder(
                                        folderKey: group.folderPath.isNotEmpty
                                            ? group.folderPath
                                            : group.folderId,
                                        folderPath: group.folderPath,
                                        currentName: group.folderName,
                                        folderId: group.folderId,
                                      ),
                                    );
                                  case 'pin':
                                    unawaited(
                                      _pinAudioShortcut(
                                        shortcutId:
                                            'audio_folder_${group.folderId.hashCode.abs()}',
                                        label: group.folderName,
                                        targetType: 'folder',
                                        targetId: group.folderId,
                                      ),
                                    );
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'shuffle',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.shuffle_rounded,
                                        size: 18,
                                        color: accent,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          l10n.playlistShuffleAll,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: oh.textPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.drive_file_rename_outline_rounded,
                                        size: 18,
                                        color: oh.textSecondary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          l10n.audioFolderRenameTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: oh.textPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'pin',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.push_pin_outlined,
                                        size: 18,
                                        color: oh.textSecondary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          l10n.mediaActionPinShortcut,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: oh.textPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      );
    }

    // 3b. Artists Tab
    if (activeTab == AudioSectionTabId.artists) {
      return AudioArtistsView(
        groups: tagIndex.artists,
        splitConfig: customization.tagSplitConfig,
        selectedGroupNotifier: _selectedArtistNotifier,
        onSelectedGroupChanged: (group) => setState(() {
          _selectedArtistName = group?.name;
          _selectionCtrl.exit();
        }),
        onPlayTracks: onPlayTracks,
        onShuffleTracks: onShuffleTracks,
        onOpenTagSettings: onOpenCustomizeSheet,
        activeTrackUri: audioState.activeTrackUri,
        isPlaying: audioState.isPlaying,
        audioMeta: audioMeta,
        onToggleFavorite: onToggleFavoriteTrack,
        onTrackMenu: onTrackMenu,
        isSelectionMode: inSelection,
        selectedUris: _selectionCtrl.selectedIds,
        onTrackLongPress: onTrackLongPress,
        onTrackSelectionToggle: (t) => _selectionCtrl.toggle(t.contentUri),
        onRefresh: _checkAndLoad,
        bottomPad: bottomPad,
      );
    }

    // 3c. Albums Tab
    if (activeTab == AudioSectionTabId.albums) {
      return AudioAlbumsView(
        groups: tagIndex.albums,
        splitConfig: customization.tagSplitConfig,
        selectedGroupNotifier: _selectedAlbumNotifier,
        onSelectedGroupChanged: (group) => setState(() {
          _selectedAlbumName = group?.name;
          _selectionCtrl.exit();
        }),
        onPlayTracks: onPlayTracks,
        onShuffleTracks: onShuffleTracks,
        onOpenTagSettings: onOpenCustomizeSheet,
        activeTrackUri: audioState.activeTrackUri,
        isPlaying: audioState.isPlaying,
        audioMeta: audioMeta,
        onToggleFavorite: onToggleFavoriteTrack,
        onTrackMenu: onTrackMenu,
        isSelectionMode: inSelection,
        selectedUris: _selectionCtrl.selectedIds,
        onTrackLongPress: onTrackLongPress,
        onTrackSelectionToggle: (t) => _selectionCtrl.toggle(t.contentUri),
        onRefresh: _checkAndLoad,
        bottomPad: bottomPad,
      );
    }

    // 3d. Genres Tab
    if (activeTab == AudioSectionTabId.genres) {
      return AudioGenresView(
        groups: tagIndex.genres,
        splitConfig: customization.tagSplitConfig,
        selectedGroupNotifier: _selectedGenreNotifier,
        onSelectedGroupChanged: (group) => setState(() {
          _selectedGenreName = group?.name;
          _selectionCtrl.exit();
        }),
        onPlayTracks: onPlayTracks,
        onShuffleTracks: onShuffleTracks,
        onOpenTagSettings: onOpenCustomizeSheet,
        activeTrackUri: audioState.activeTrackUri,
        isPlaying: audioState.isPlaying,
        audioMeta: audioMeta,
        onToggleFavorite: onToggleFavoriteTrack,
        onTrackMenu: onTrackMenu,
        isSelectionMode: inSelection,
        selectedUris: _selectionCtrl.selectedIds,
        onTrackLongPress: onTrackLongPress,
        onTrackSelectionToggle: (t) => _selectionCtrl.toggle(t.contentUri),
        onRefresh: _checkAndLoad,
        bottomPad: bottomPad,
      );
    }

    // 4. Audio Playlists Tab (Auto Smart Playlists above User Playlists)
    if (activeTab == AudioSectionTabId.playlists) {
      return RefreshIndicator(
        color: accent,
        backgroundColor: oh.surfaceCard,
        onRefresh: _checkAndLoad,
        child: ListView(
          padding: EdgeInsets.only(bottom: bottomPad),
          children: [
            AudioSmartPlaylistsSection(
              playlists: smartPlaylists,
              shrinkWrapCards: true,
              onSelectPlaylist: (pl) => setState(() {
                _selectedSmartPlaylistKind = pl.kind;
                _selectionCtrl.exit();
              }),
              onPlayTracks: onPlayTracks,
              onShuffleTracks: onShuffleTracks,
              onAddAllToQueue: (tracks) {
                for (final t in tracks) {
                  audioNotifier.addToQueue(t);
                }
                if (mounted && tracks.isNotEmpty) {
                  showOhSnackBar(context, l10n.audioAddedToQueue);
                }
              },
              onSaveAsPlaylist: _saveSmartPlaylistAsRegular,
              onPinShortcut: (pl) => _pinAudioShortcut(
                shortcutId: 'audio_smart_${pl.kind.key}',
                label: AudioSmartPlaylistsSection.titleForKind(pl.kind, l10n),
                targetType: 'smart_playlist',
                targetId: pl.kind.key,
              ),
              activeTrackUri: audioState.activeTrackUri,
              isPlaying: audioState.isPlaying,
              audioMeta: audioMeta,
              onToggleFavorite: onToggleFavoriteTrack,
              onTrackMenu: onTrackMenu,
              isSelectionMode: inSelection,
              selectedUris: _selectionCtrl.selectedIds,
              onTrackLongPress: onTrackLongPress,
              onTrackSelectionToggle: (t) =>
                  _selectionCtrl.toggle(t.contentUri),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
              child: Row(
                children: [
                  Icon(Icons.queue_music_rounded, size: 16, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.audioTabPlaylists,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: oh.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (playlistViews.isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: _createAudioPlaylist,
                      icon: Icon(Icons.add_rounded, size: 16, color: accent),
                      label: Text(
                        l10n.audioPlaylistCreate,
                        style: TextStyle(
                          color: accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (playlistViews.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: oh.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: oh.borderHairline),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.audioPlaylistEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: oh.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: OHTheme.contrastSafeOnColor(accent),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _createAudioPlaylist,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(
                          l10n.audioPlaylistCreate,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final view in playlistViews)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Material(
                    color: oh.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: oh.borderHairline),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          setState(() => _selectedPlaylistId = view.playlist.id),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.queue_music_rounded,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    view.playlist.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: oh.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    view.tracks.isEmpty
                                        ? l10n.audioTracksCountPlural(0)
                                        : '${l10n.audioTracksCountPlural(view.tracks.length)} · ${Formatters.ltrIsolate(Formatters.formatDurationMs(view.totalDurationMs))}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: oh.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (view.tracks.isNotEmpty)
                              IconButton(
                                tooltip: l10n.playlistPlayAll,
                                onPressed: () => audioNotifier.playTrack(
                                  view.tracks.first,
                                  engineFactory: widget.engineFactory,
                                  queue: view.tracks,
                                  startIndex: 0,
                                ),
                                icon: Icon(
                                  Icons.play_arrow_rounded,
                                  color: accent,
                                ),
                              ),
                            PopupMenuButton<String>(
                              color: oh.surfaceElevated,
                              icon: Icon(
                                Icons.more_vert_rounded,
                                color: oh.textSecondary,
                              ),
                              onSelected: (act) {
                                if (act == 'rename') {
                                  _renameAudioPlaylist(view.playlist);
                                } else if (act == 'pin') {
                                  unawaited(
                                    _pinAudioShortcut(
                                      shortcutId:
                                          'audio_playlist_${view.playlist.id}',
                                      label: view.playlist.name,
                                      targetType: 'playlist',
                                      targetId: '${view.playlist.id}',
                                    ),
                                  );
                                } else if (act == 'delete') {
                                  _deleteAudioPlaylist(view.playlist);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: Text(
                                    l10n.audioPlaylistRename,
                                    style: TextStyle(color: oh.textPrimary),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'pin',
                                  child: Text(
                                    l10n.mediaActionPinShortcut,
                                    style: TextStyle(color: oh.textPrimary),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    l10n.audioPlaylistDelete,
                                    style: TextStyle(color: oh.danger),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
      );
    }

    // 5. All Tracks Tab (with slim Play All + Shuffle All + Sort bar)
    return Column(
      children: [
        if (visibleTracks.isNotEmpty)
          AudioQuickPlayBar(
            playAllKey: const ValueKey('audio_tracks_play_all_btn'),
            shuffleAllKey: const ValueKey('audio_tracks_shuffle_all_btn'),
            sortKey: const ValueKey('audio_tracks_sort_btn'),
            enabled: true,
            onPlayAll: () => audioNotifier.playTrack(
              visibleTracks.first,
              engineFactory: widget.engineFactory,
              queue: visibleTracks,
              startIndex: 0,
            ),
            onShuffleAll: () => audioNotifier.playShuffled(
              visibleTracks,
              engineFactory: widget.engineFactory,
            ),
            onSortTap: _openSortSheet,
            sortActive: _hasUserSelectedSort,
          ),
        Expanded(
          child: _buildTrackList(
            context: context,
            l10n: l10n,
            accent: accent,
            tracks: visibleTracks,
            audioState: audioState,
            audioNotifier: audioNotifier,
            inSelection: inSelection,
            bottomPad: bottomPad,
            audioMeta: audioMeta,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, AppLocalizations l10n) {
    final oh = context.ohColors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.music_note_rounded,
              color: oh.textMuted,
              size: 40,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.audioEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(color: oh.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackList({
    required BuildContext context,
    required AppLocalizations l10n,
    required Color accent,
    required List<AudioItem> tracks,
    required _AudioPlaybackUiSlice audioState,
    required AudioPlaybackNotifier audioNotifier,
    required bool inSelection,
    required double bottomPad,
    required Map<String, AudioExtraMeta> audioMeta,
  }) {
    if (tracks.isEmpty) {
      return _buildEmptyState(context, l10n);
    }
    final oh = context.ohColors;
    return RefreshIndicator(
      color: accent,
      backgroundColor: oh.surfaceCard,
      onRefresh: _checkAndLoad,
      child: ListView.builder(
        addAutomaticKeepAlives: false,
        scrollCacheExtent: const ScrollCacheExtent.pixels(500),
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
        itemCount: tracks.length,
        itemBuilder: (ctx, idx) => Padding(
          padding: EdgeInsets.only(bottom: idx < tracks.length - 1 ? 8 : 0),
          child: _buildTrackCard(
            context: ctx,
            l10n: l10n,
            accent: accent,
            track: tracks[idx],
            tracks: tracks,
            index: idx,
            audioState: audioState,
            audioNotifier: audioNotifier,
            inSelection: inSelection,
            audioMeta: audioMeta,
            isFavorite: audioMeta[tracks[idx].contentUri]?.isFavorite == true,
          ),
        ),
      ),
    );
  }

  Widget _buildTrackCard({
    required BuildContext context,
    required AppLocalizations l10n,
    required Color accent,
    required AudioItem track,
    required List<AudioItem> tracks,
    required int index,
    required _AudioPlaybackUiSlice audioState,
    required AudioPlaybackNotifier audioNotifier,
    required bool inSelection,
    required bool isFavorite,
    Map<String, AudioExtraMeta>? audioMeta,
    Playlist? playlistForRemoval,
    int? dragIndex,
  }) {
    final oh = context.ohColors;
    final isCurrent = audioState.activeTrackUri == track.contentUri;
    final isSelected = _selectionCtrl.isSelected(track.contentUri);
    final hist = _audioHistoryByUri[track.contentUri];
    final progress = (hist != null && !hist.isCompleted && hist.durationMs > 0)
        ? (hist.lastPositionMs / hist.durationMs).clamp(0.0, 1.0)
        : 0.0;
    final cachedPres = _memoTrackPresentationByUri[track.contentUri];
    final String metaLine;
    final TextDirection? titleDir;
    if (cachedPres != null) {
      metaLine = cachedPres.metaLine;
      titleDir = cachedPres.titleDir;
    } else {
      final folderLabel = _folderNameFor(track, l10n);
      metaLine = [
        _localizedArtist(track, l10n),
        if (folderLabel.isNotEmpty) folderLabel,
        Formatters.ltrIsolate(track.formatBadge),
        Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs)),
        if (track.sizeBytes > 0)
          Formatters.ltrIsolate(Formatters.formatFileSize(track.sizeBytes)),
      ].join(' · ');
      titleDir = !_rtlCharRegex.hasMatch(track.title) ? TextDirection.ltr : null;
    }

    return RepaintBoundary(
      child: Material(
        color: isSelected
            ? accent.withValues(alpha: 0.20)
            : (isCurrent ? accent.withValues(alpha: 0.14) : oh.surfaceCard),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isSelected || isCurrent
                ? accent.withValues(alpha: 0.65)
                : oh.borderHairline,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (inSelection) {
              _selectionCtrl.toggle(track.contentUri);
              return;
            }
            audioNotifier.playTrack(
              track,
              engineFactory: widget.engineFactory,
              queue: tracks,
              startIndex: index,
            );
          },
          onLongPress: () {
            HapticFeedback.mediumImpact();
            if (!inSelection) {
              _selectionCtrl.enterWith(track.contentUri);
            } else {
              _selectionCtrl.toggle(track.contentUri);
            }
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (inSelection)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: Icon(
                          isSelected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: isSelected ? accent : oh.textMuted,
                          size: 22,
                        ),
                      ),
                    AudioCachedArtwork(
                      track: track,
                      audioMeta: audioMeta != null
                          ? audioMeta[track.contentUri]
                          : ref
                              .read(extendedMetadataProvider)
                              .audioFor(track.contentUri),
                      size: 44,
                      borderRadius: 10,
                      accentColor: accent,
                      playingOverlay: isCurrent && audioState.isPlaying,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            textDirection: titleDir,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent ? accent : oh.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            metaLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: oh.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!inSelection)
                      Semantics(
                        button: true,
                        label: isFavorite
                            ? l10n.audioFavoriteRemove
                            : l10n.audioFavoriteAdd,
                        child: Material(
                          color: Colors.transparent,
                          shape: const CircleBorder(),
                          child: InkWell(
                            key: ValueKey(
                              'audio_track_fav_btn_${track.contentUri}',
                            ),
                            customBorder: const CircleBorder(),
                            onTap: () => ref
                                .read(extendedMetadataProvider.notifier)
                                .toggleAudioFavorite(track.contentUri),
                            onLongPress: () =>
                                AudioFavoriteCategoriesSheet.show(
                              context,
                              contentUris: [track.contentUri],
                              title: track.title,
                            ),
                            child: SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: Icon(
                                  isFavorite
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: isFavorite ? accent : oh.textSecondary,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (!inSelection && playlistForRemoval != null) ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: l10n.playlistDelete,
                        onPressed: () async {
                          final store = ref.read(dataStoreProvider);
                          await store.removeVideoFromPlaylist(
                            playlistForRemoval.id,
                            track.contentUri,
                          );
                          if (!context.mounted) return;
                          showOhSnackBar(
                            context,
                            l10n.playlistItemRemovedNotice,
                            actionLabel: l10n.actionUndo,
                            onAction: () => store.addVideosToPlaylist(
                              playlistForRemoval.id,
                              [track.contentUri],
                            ),
                          );
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          color: oh.textSecondary,
                          size: 18,
                        ),
                      ),
                      if (dragIndex != null)
                        ReorderableDragStartListener(
                          index: dragIndex,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              Icons.drag_handle_rounded,
                              color: oh.textMuted,
                              size: 20,
                            ),
                          ),
                        ),
                    ] else if (!inSelection)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        padding: EdgeInsets.zero,
                        tooltip: l10n.actionMore,
                        onPressed: () => showMediaActionsSheet(
                          context,
                          title: track.title,
                          subtitle:
                              '${_localizedArtist(track, l10n)} · ${_localizedAlbum(track, l10n)}',
                          actionContext: MediaActionContext.audio,
                          isFavorite: isFavorite,
                          onAction: (act) =>
                              _handleTrackAction(track, act, tracks, index),
                        ),
                        icon: Icon(
                          Icons.more_vert_rounded,
                          color: oh.textSecondary,
                          size: 20,
                        ),
                      ),
                  ],
                ),
                if (progress > 0.02) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 2.5,
                      color: accent,
                      backgroundColor: oh.borderHairline,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFavoriteCategoriesForSelection(List<AudioItem> selectedTracks) {
    if (selectedTracks.isEmpty) return;
    AudioFavoriteCategoriesSheet.show(
      context,
      contentUris: selectedTracks.map((t) => t.contentUri).toList(),
    );
  }
}

class _AudioTabChip extends StatelessWidget {
  const _AudioTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final onAccent = OHTheme.contrastSafeOnColor(accent);
    final textFg = selected ? onAccent : oh.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? accent : oh.surfaceCard,
        borderRadius: BorderRadius.circular(OHRadii.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(OHRadii.pill),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(OHRadii.pill),
              border: Border.all(
                color: selected ? accent : oh.borderHairline,
              ),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textFg,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FolderModeSegmentBtn extends StatelessWidget {
  const _FolderModeSegmentBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    final fg = selected ? OHTheme.contrastSafeOnColor(accent) : oh.textSecondary;
    return Material(
      color: selected ? accent : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioSelectionTopBar extends StatelessWidget {
  const _AudioSelectionTopBar({
    required this.controller,
    required this.totalVisibleCount,
    required this.onClose,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onInvertSelection,
  });

  final SelectionController controller;
  final int totalVisibleCount;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;
  final VoidCallback onInvertSelection;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (ctx, _) {
        final l10n = AppLocalizations.of(ctx)!;
        final colors = ctx.ohColors;
        final accent = Theme.of(ctx).colorScheme.primary;
        final count = controller.count;
        final allSelected = totalVisibleCount > 0 && count >= totalVisibleCount;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surfaceCard,
            border: Border(
              bottom: BorderSide(color: colors.borderHairline),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(ctx).closeButtonTooltip,
                onPressed: onClose,
                icon: Icon(Icons.close_rounded, color: colors.textPrimary),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Text(
                  l10n.fileOpSelectedCount(count),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('audio_selection_invert_btn'),
                tooltip: l10n.selectionInvert,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                onPressed: totalVisibleCount == 0
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onInvertSelection();
                      },
                icon: Icon(
                  Icons.flip_rounded,
                  size: 20,
                  color: totalVisibleCount == 0 ? colors.textMuted : accent,
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  if (allSelected) {
                    onDeselectAll();
                  } else {
                    onSelectAll();
                  }
                },
                child: Text(
                  allSelected ? l10n.fileOpDeselectAll : l10n.fileOpSelectAll,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AudioSelectionBottomBar extends StatelessWidget {
  const _AudioSelectionBottomBar({
    required this.controller,
    required this.isBusy,
    required this.onEditTags,
    required this.onShare,
    required this.onCopy,
    required this.onMove,
    required this.onAddToPlaylist,
    required this.onFavorite,
    required this.onDelete,
  });

  final SelectionController controller;
  final bool isBusy;
  final VoidCallback onEditTags;
  final VoidCallback onShare;
  final VoidCallback onCopy;
  final VoidCallback onMove;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onFavorite;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (ctx, _) {
        final l10n = AppLocalizations.of(ctx)!;
        final colors = ctx.ohColors;
        final accent = Theme.of(ctx).colorScheme.primary;
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final disabled = isBusy || controller.count == 0;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: colors.glassFill,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: colors.glassStroke),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _AudioSelectionActionBtn(
                  key: const ValueKey('audio_selection_edit_tags_btn'),
                  icon: Icons.label_outline_rounded,
                  label: l10n.mediaActionEditTags,
                  color: accent,
                  onTap: disabled ? null : onEditTags,
                ),
              ),
              Expanded(
                child: _AudioSelectionActionBtn(
                  icon: Icons.share_rounded,
                  label: l10n.actionShare,
                  color: colors.textPrimary,
                  onTap: disabled ? null : onShare,
                ),
              ),
              Expanded(
                child: _AudioSelectionActionBtn(
                  icon: Icons.drive_file_move_rounded,
                  label: l10n.fileOpMove,
                  color: colors.textPrimary,
                  onTap: disabled ? null : onMove,
                ),
              ),
              Expanded(
                child: _AudioSelectionActionBtn(
                  icon: Icons.playlist_add_rounded,
                  label: l10n.playlistsTitle,
                  color: accent,
                  onTap: disabled ? null : onAddToPlaylist,
                ),
              ),
              Expanded(
                child: _AudioSelectionActionBtn(
                  icon: Icons.delete_outline_rounded,
                  label: l10n.fileOpDelete,
                  color: colors.danger,
                  onTap: disabled ? null : onDelete,
                ),
              ),
              Expanded(
                child: PopupMenuButton<String>(
                  enabled: !disabled,
                  color: colors.surfaceCard,
                  onSelected: (value) {
                    switch (value) {
                      case 'copy':
                        onCopy();
                      case 'favorite':
                        onFavorite();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'copy',
                      child: Row(
                        children: [
                          Icon(
                            Icons.file_copy_outlined,
                            size: 18,
                            color: colors.textPrimary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            l10n.fileOpCopy,
                            style: TextStyle(color: colors.textPrimary),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'favorite',
                      child: Row(
                        children: [
                          Icon(Icons.favorite_rounded, size: 18, color: accent),
                          const SizedBox(width: 10),
                          Text(
                            l10n.audioFavoriteAdd,
                            style: TextStyle(color: colors.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ],
                  child: Opacity(
                    opacity: disabled ? 0.45 : 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 2,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.more_horiz_rounded,
                              color: disabled
                                  ? colors.textMuted
                                  : colors.textPrimary,
                              size: 21,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.actionMore,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: disabled
                                    ? colors.textMuted
                                    : colors.textPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AudioSelectionActionBtn extends StatelessWidget {
  const _AudioSelectionActionBtn({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ohColors;
    final enabled = onTap != null;
    final effectiveColor = enabled ? color : colors.textMuted;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: effectiveColor, size: 20),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: effectiveColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final oh = context.ohColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: TextStyle(
              color: oh.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: oh.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
