import 'dart:async';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/active_selection_host.dart';
import '../../core/selection/selection_controller.dart';
import '../../core/theme/oh_theme.dart';
import '../../core/util/formatters.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/file_reference_migrator.dart';
import '../../data/media/library_query_processor.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../components/media_actions/media_action_system.dart';
import '../components/oh_dialogs.dart';
import '../library/file_operations_sheets.dart';
import '../player/player_controller.dart';
import 'audio_bookmarks_sheet.dart';
import 'audio_playback_notifier.dart';
import 'audio_queue_sheet.dart';
import 'full_audio_player_sheet.dart';

export 'audio_playback_notifier.dart';

enum _AudioSectionTab { tracks, folders, playlists }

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
  final SelectionController _selectionCtrl = SelectionController();

  bool _hasPermission = false;
  bool _isLoading = true;
  bool _isFileOpBusy = false;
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
  _AudioSectionTab _activeTab = _AudioSectionTab.tracks;
  String? _selectedFolderId;
  int? _selectedPlaylistId;
  bool _isScrubbing = false;
  double _scrubFraction = 0.0;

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
    _selectionCtrl.addListener(_syncSelectionHost);
    unawaited(_loadPersistedSort());
    Future.microtask(() {
      if (!mounted) return;
      ref.read(audioPlaybackProvider.notifier).syncSkipSeconds(
            widget.skipBackwardSeconds,
            widget.skipForwardSeconds,
          );
    });
    _bindStreams();
    _checkAndLoad();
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
      setState(() {
        _audioHistoryByUri = {
          for (final h in rows) h.contentUri: h,
        };
      });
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
        setState(() {
          _hasPermission = false;
          _isLoading = false;
        });
        return;
      }
      final list = await service.scanLocalAudio();
      if (!mounted) return;
      setState(() {
        _hasPermission = true;
        _tracks = list;
        _isLoading = false;
      });
      _selectionCtrl.pruneMissing(list.map((t) => t.contentUri).toSet());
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
        setState(() {
          _hasPermission = true;
          _tracks = list;
          _isLoading = false;
        });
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

  List<AudioItem> _computeVisibleTracks(int minDurationSec) {
    final configById = <String, AudioFolderConfig>{
      for (final c in _folderConfigs) c.folderId: c,
    };
    final configByPath = <String, AudioFolderConfig>{
      for (final c in _folderConfigs)
        if (c.folderPath.trim().isNotEmpty)
          c.folderPath.replaceAll('\\', '/').trim().toLowerCase(): c,
    };

    final minMs = minDurationSec > 0 ? minDurationSec * 1000 : 0;
    final filtered = _tracks.where((t) {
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
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        final matches = t.title.toLowerCase().contains(q) ||
            t.artist.toLowerCase().contains(q) ||
            t.album.toLowerCase().contains(q) ||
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
        _AudioFolderGroup(
          folderId: entry.key,
          folderName: nameMap[entry.key] ?? l10n.audioLocalAlbumDefault,
          folderPath: pathMap[entry.key] ?? '',
          tracks: entry.value,
          totalSizeBytes: entry.value.fold<int>(
            0,
            (sum, t) => sum + (t.sizeBytes > 0 ? t.sizeBytes : 0),
          ),
        ),
    ];
    groups.sort(
      (a, b) => a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase()),
    );
    return groups;
  }

  List<_AudioPlaylistView> _buildAudioPlaylists() {
    final byUri = <String, AudioItem>{
      for (final t in _tracks) t.contentUri: t,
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
      setState(() {
        _sortConfig = MediaSortConfig(field: field, direction: dir);
        _hasUserSelectedSort = true;
      });
    } catch (_) {}
  }

  Future<void> _persistSort(MediaSortConfig config) async {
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
    final widgetSync = ref.read(continueWatchingWidgetSyncProvider);
    return FileReferenceMigrator(
      store,
      onExtendedMetadataMigrate: (oldUri, newUri, {newTitle}) =>
          ext.migrateVideoUri(oldUri, newUri),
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
          _activeTab = _AudioSectionTab.folders;
          _selectedFolderId = fid;
          _selectedPlaylistId = null;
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
    final accent = Theme.of(context).colorScheme.primary;
    await showModalBottomSheet<void>(
      context: context,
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
              color: OHPalette.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: OHPalette.borderHairline),
            ),
            child: Column(
              children: [
                _InfoRow(
                  label: l10n.audioTabTracks,
                  value: track.title,
                  accent: accent,
                ),
                const Divider(height: 16, color: OHPalette.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoFolder,
                  value: _folderNameFor(track, l10n),
                  accent: accent,
                ),
                const Divider(height: 16, color: OHPalette.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoDuration,
                  value: Formatters.ltrIsolate(
                    Formatters.formatDurationMs(track.durationMs),
                  ),
                  accent: accent,
                ),
                const Divider(height: 16, color: OHPalette.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoFileSize,
                  value: Formatters.formatFileSize(track.sizeBytes),
                  accent: accent,
                ),
                const Divider(height: 16, color: OHPalette.borderHairline),
                _InfoRow(
                  label: l10n.mediaInfoContainer,
                  value: track.mimeType.isNotEmpty
                      ? track.mimeType
                      : track.formatBadge,
                  accent: accent,
                ),
                if (track.filePath.isNotEmpty) ...[
                  const Divider(height: 16, color: OHPalette.borderHairline),
                  _InfoRow(
                    label: l10n.mediaInfoPath,
                    value: track.filePath,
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

  // --- Audio Folder Management Sheet (Phase 5.2) ---

  Future<void> _showManageAudioFoldersSheet() async {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final store = ref.read(dataStoreProvider);
    final bridge = ref.read(platformBridgeProvider);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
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
                      color: OHPalette.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: OHPalette.borderHairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.audioMinDurationTitle,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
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
                                label: Text(l10n.audioMinDurationValue(sec)),
                                selected: minDur == sec,
                                selectedColor: accent,
                                backgroundColor: OHPalette.surfaceCard,
                                labelStyle: TextStyle(
                                  color: minDur == sec
                                      ? Colors.black
                                      : OHPalette.textPrimary,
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
                            style: const TextStyle(
                              color: OHPalette.textPrimary,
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
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: OHPalette.textPrimary,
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
                          style:
                              const TextStyle(color: OHPalette.textSecondary),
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
                            return Container(
                              decoration: BoxDecoration(
                                color: OHPalette.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: included
                                      ? OHPalette.borderHairline
                                      : OHPalette.cinemaRed
                                          .withValues(alpha: 0.4),
                                ),
                              ),
                              child: ListTile(
                                leading: Icon(
                                  Icons.folder_rounded,
                                  color: included
                                      ? accent
                                      : OHPalette.textMuted,
                                ),
                                title: Text(
                                  info.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OHPalette.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  '${l10n.audioTracksCountPlural(info.count)} · ${included ? l10n.audioFolderIncludedBadge : l10n.audioFolderExcludedBadge}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OHPalette.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (fid.startsWith('content://'))
                                      IconButton(
                                        tooltip: l10n.extStorageRemoveGrant,
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: OHPalette.textMuted,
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
                                      activeThumbColor: Colors.black,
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
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => OhBottomSheetContainer(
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
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                child: Center(
                  child: Text(
                    l10n.audioPlaylistEmpty,
                    style: const TextStyle(color: OHPalette.textSecondary),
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
                    color: OHPalette.surfaceElevated,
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
                        style: const TextStyle(
                          color: OHPalette.textPrimary,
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
      ),
    );
  }

  Future<void> _playAudioPlaylistShuffled(List<AudioItem> tracks) async {
    if (tracks.isEmpty) return;
    final shuffled = List<AudioItem>.of(tracks)..shuffle(math.Random());
    final notifier = ref.read(audioPlaybackProvider.notifier);
    if (!ref.read(audioPlaybackProvider).shuffleEnabled) {
      notifier.toggleShuffle();
    }
    await notifier.playTrack(
      shuffled.first,
      engineFactory: widget.engineFactory,
      queue: shuffled,
      startIndex: 0,
    );
  }

  // --- Sleep Timer Sheet ---

  Future<void> _showAudioSleepTimerSheet(
    BuildContext context,
    AppLocalizations l10n,
    Color accent,
    AudioPlaybackState audioState,
    AudioPlaybackNotifier notifier,
  ) async {
    final options = <(AudioSleepTimerMode, String)>[
      (AudioSleepTimerMode.off, l10n.audioSleepOff),
      (AudioSleepTimerMode.minutes15, Formatters.ltrIsolate('15m')),
      (AudioSleepTimerMode.minutes30, Formatters.ltrIsolate('30m')),
      (AudioSleepTimerMode.minutes45, Formatters.ltrIsolate('45m')),
      (AudioSleepTimerMode.minutes60, Formatters.ltrIsolate('60m')),
      (AudioSleepTimerMode.endOfTrack, l10n.audioSleepEndOfTrack),
    ];

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => OhBottomSheetContainer(
        title: l10n.audioSleepTimerTitle,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            for (final (mode, label) in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: audioState.sleepTimerMode == mode
                      ? accent.withValues(alpha: 0.16)
                      : OHPalette.surfaceElevated,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: audioState.sleepTimerMode == mode
                          ? accent
                          : OHPalette.borderHairline,
                    ),
                  ),
                  child: ListTile(
                    dense: true,
                    title: Text(
                      label,
                      style: TextStyle(
                        color: audioState.sleepTimerMode == mode
                            ? accent
                            : OHPalette.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: audioState.sleepTimerMode == mode
                        ? Icon(Icons.check_rounded, color: accent, size: 18)
                        : null,
                    onTap: () {
                      notifier.setSleepTimer(mode);
                      Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatSleepLabel(AudioPlaybackState audioState, AppLocalizations l10n) {
    if (audioState.sleepTimerMode == AudioSleepTimerMode.endOfTrack) {
      return l10n.audioSleepEndOfTrack;
    }
    if (audioState.sleepRemainingSec > 0) {
      final m = audioState.sleepRemainingSec ~/ 60;
      final s = audioState.sleepRemainingSec % 60;
      return Formatters.ltrIsolate(
        '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}',
      );
    }
    return l10n.audioSleepTimerTitle;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _audioChangeDebounce?.cancel();
    unawaited(_audioChangeSub?.cancel());
    unawaited(_folderCfgSub?.cancel());
    unawaited(_playlistsSub?.cancel());
    unawaited(_playlistItemsSub?.cancel());
    unawaited(_audioHistorySub?.cancel());
    _selectionCtrl.removeListener(_syncSelectionHost);
    _selectionCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _syncSelectionHost() {
    if (!mounted) return;
    final host = ref.read(activeSelectionHostProvider.notifier);
    if (!_selectionCtrl.isSelectionMode) {
      host.clearOverlay(_kSelectionOwnerId);
      return;
    }
    final selectedTracks = <AudioItem>[
      for (final t in _tracks)
        if (_selectionCtrl.isSelected(t.contentUri)) t,
    ];
    host.setOverlay(
      ActiveSelectionOverlay(
        ownerId: _kSelectionOwnerId,
        selectedCount: _selectionCtrl.count,
        onCancel: _selectionCtrl.exit,
        barBuilder: (ctx) => SelectionBottomActionBar(
          controller: _selectionCtrl,
          selectedCount: _selectionCtrl.count,
          isBusy: _isFileOpBusy,
          showVault: false,
          onShare: () => _shareTracks(selectedTracks),
          onCopy: () => _transferTracks(selectedTracks, isCopy: true),
          onMove: () => _transferTracks(selectedTracks, isCopy: false),
          onAddToPlaylist: () => _showAddAudioToPlaylistSheet(
            selectedTracks.map((t) => t.contentUri).toList(),
          ),
          onVault: () {},
          onDelete: () => _moveTracksToRecycleBin(selectedTracks),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final audioState = ref.watch(audioPlaybackProvider);
    final audioNotifier = ref.read(audioPlaybackProvider.notifier);
    final minDurationSec = ref
            .watch(userPreferencesProvider)
            .asData
            ?.value
            .audioMinDurationSec ??
        0;
    final activeTrack = audioState.activeTrack;

    ref.listen<int>(audioLibraryRefreshSignalProvider, (_, _) {
      if (mounted) unawaited(_checkAndLoad());
    });

    final visibleTracks = _computeVisibleTracks(minDurationSec);
    final folderGroups = _buildFolderGroups(visibleTracks, l10n);
    final playlistViews = _buildAudioPlaylists();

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

    final activeSelectionList = activeFolder != null
        ? activeFolder.tracks
        : (activePlaylist != null ? activePlaylist.tracks : visibleTracks);

    return ListenableBuilder(
      listenable: _selectionCtrl,
      builder: (context, _) {
        final inSelection = _selectionCtrl.isSelectionMode;
        final selectedTracks = [
          for (final t in activeSelectionList)
            if (_selectionCtrl.isSelected(t.contentUri)) t,
        ];

        return PopScope(
          canPop: !inSelection &&
              _selectedFolderId == null &&
              _selectedPlaylistId == null,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (inSelection) {
              _selectionCtrl.exit();
            } else if (_selectedFolderId != null) {
              setState(() => _selectedFolderId = null);
            } else if (_selectedPlaylistId != null) {
              setState(() => _selectedPlaylistId = null);
            }
          },
          child: ColoredBox(
            color: OHPalette.trueBlack,
            child: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  Column(
                    children: [
                      // Selection Top Bar OR Normal Header
                      if (inSelection)
                        SelectionTopBar(
                          selectedCount: _selectionCtrl.count,
                          controller: _selectionCtrl,
                          totalVisibleCount: activeSelectionList.length,
                          onClose: _selectionCtrl.exit,
                          onSelectAll: () => _selectionCtrl.selectAll(
                            activeSelectionList.map((t) => t.contentUri),
                          ),
                          onDeselectAll: _selectionCtrl.deselectAll,
                        )
                      else
                        _buildHeader(
                          context: context,
                          l10n: l10n,
                          accent: accent,
                          audioState: audioState,
                          visibleCount: visibleTracks.length,
                          activeFolder: activeFolder,
                          activePlaylist: activePlaylist,
                        ),

                      if (_isLoading)
                        const Expanded(
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (!_hasPermission)
                        _buildPermissionView(context, l10n, accent)
                      else ...[
                        // Search & Segmented Tabs (Tracks / Folders / Playlists)
                        if (activeFolder == null && activePlaylist == null) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) => setState(() => _query = v),
                              style: const TextStyle(
                                color: OHPalette.textPrimary,
                              ),
                              decoration: InputDecoration(
                                hintText: l10n.audioSearchHint,
                                hintStyle:
                                    const TextStyle(color: OHPalette.textMuted),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: OHPalette.textSecondary,
                                ),
                                suffixIcon: _query.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                          color: OHPalette.textSecondary,
                                        ),
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          setState(() => _query = '');
                                        },
                                      )
                                    : null,
                                filled: true,
                                fillColor: OHPalette.surfaceCard,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: OHPalette.borderHairline,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: OHPalette.borderHairline,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _AudioTabChip(
                                    label: l10n.audioTabTracks,
                                    selected:
                                        _activeTab == _AudioSectionTab.tracks,
                                    accent: accent,
                                    onTap: () => setState(() {
                                      _activeTab = _AudioSectionTab.tracks;
                                      _selectionCtrl.exit();
                                    }),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _AudioTabChip(
                                    label: l10n.audioTabFolders,
                                    selected:
                                        _activeTab == _AudioSectionTab.folders,
                                    accent: accent,
                                    onTap: () => setState(() {
                                      _activeTab = _AudioSectionTab.folders;
                                      _selectionCtrl.exit();
                                    }),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _AudioTabChip(
                                    label: l10n.audioTabPlaylists,
                                    selected: _activeTab ==
                                        _AudioSectionTab.playlists,
                                    accent: accent,
                                    onTap: () => setState(() {
                                      _activeTab = _AudioSectionTab.playlists;
                                      _selectionCtrl.exit();
                                    }),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Active Tab / Detail Content
                        Expanded(
                          child: _buildBodyContent(
                            context: context,
                            l10n: l10n,
                            accent: accent,
                            audioState: audioState,
                            audioNotifier: audioNotifier,
                            visibleTracks: visibleTracks,
                            folderGroups: folderGroups,
                            playlistViews: playlistViews,
                            activeFolder: activeFolder,
                            activePlaylist: activePlaylist,
                            inSelection: inSelection,
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Multi-Selection Floating Bottom Action Bar
                  if (inSelection)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16 + MediaQuery.paddingOf(context).bottom,
                      child: SelectionBottomActionBar(
                        controller: _selectionCtrl,
                        selectedCount: _selectionCtrl.count,
                        isBusy: _isFileOpBusy,
                        showVault: false,
                        onShare: () => _shareTracks(selectedTracks),
                        onCopy: () =>
                            _transferTracks(selectedTracks, isCopy: true),
                        onMove: () =>
                            _transferTracks(selectedTracks, isCopy: false),
                        onAddToPlaylist: () => _showAddAudioToPlaylistSheet(
                          selectedTracks.map((t) => t.contentUri).toList(),
                        ),
                        onVault: () {},
                        onDelete: () => _moveTracksToRecycleBin(selectedTracks),
                      ),
                    )
                  // Floating Mini Audio Player (hidden while selection bar is active)
                  else if (activeTrack != null)
                    _buildMiniAudioPlayer(
                      context: context,
                      l10n: l10n,
                      accent: accent,
                      audioState: audioState,
                      audioNotifier: audioNotifier,
                      activeTrack: activeTrack,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader({
    required BuildContext context,
    required AppLocalizations l10n,
    required Color accent,
    required AudioPlaybackState audioState,
    required int visibleCount,
    required _AudioFolderGroup? activeFolder,
    required _AudioPlaylistView? activePlaylist,
  }) {
    final isDetail = activeFolder != null || activePlaylist != null;
    final headerTitle = activeFolder != null
        ? activeFolder.folderName
        : (activePlaylist != null
            ? activePlaylist.playlist.name
            : l10n.audioSectionTitle);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          if (isDetail)
            IconButton(
              onPressed: () => setState(() {
                _selectedFolderId = null;
                _selectedPlaylistId = null;
                _selectionCtrl.exit();
              }),
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: OHPalette.textPrimary,
              ),
            ),
          Expanded(
            child: Text(
              headerTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (!isDetail && _activeTab == _AudioSectionTab.playlists)
            IconButton(
              tooltip: l10n.audioPlaylistCreate,
              onPressed: _createAudioPlaylist,
              icon: Icon(Icons.playlist_add_rounded, color: accent),
            ),
          if (!isDetail) ...[
            IconButton(
              tooltip: l10n.sortFieldName,
              onPressed: () async {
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
              },
              icon: const Icon(
                Icons.sort_rounded,
                color: OHPalette.textSecondary,
              ),
            ),
            IconButton(
              tooltip: l10n.audioManageFolders,
              onPressed: _showManageAudioFoldersSheet,
              icon: const Icon(
                Icons.folder_special_outlined,
                color: OHPalette.textSecondary,
              ),
            ),
          ],
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
            IconButton(
              tooltip: l10n.iosImportFiles,
              onPressed: () async {
                final count = await ref
                    .read(mediaSourceServiceProvider)
                    .importFilesToIosDocuments();
                if (count > 0 && mounted) {
                  await _checkAndLoad();
                }
              },
              icon: Icon(Icons.upload_file_rounded, color: accent),
            ),
          if (audioState.activeTrack == null && audioState.queue.isNotEmpty)
            IconButton(
              tooltip: l10n.audioQueueTitle,
              onPressed: () => AudioQueueSheet.show(
                context,
                engineFactory: widget.engineFactory,
              ),
              icon: Badge(
                label: Text('${audioState.queue.length}'),
                backgroundColor: accent,
                textColor: Colors.black,
                child: const Icon(
                  Icons.queue_music_rounded,
                  color: OHPalette.textPrimary,
                ),
              ),
            ),
          if (!isDetail)
            IconButton(
              onPressed: _checkAndLoad,
              icon: const Icon(
                Icons.refresh_rounded,
                color: OHPalette.textSecondary,
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(50),
            ),
            child: Text(
              Formatters.ltrIsolate(
                '${activeFolder?.tracks.length ?? activePlaylist?.tracks.length ?? visibleCount}',
              ),
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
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
              style: const TextStyle(color: OHPalette.textSecondary),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _requestPermission,
              child: Text(
                l10n.permissionGrantBtn,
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
    required AudioPlaybackState audioState,
    required AudioPlaybackNotifier audioNotifier,
    required List<AudioItem> visibleTracks,
    required List<_AudioFolderGroup> folderGroups,
    required List<_AudioPlaylistView> playlistViews,
    required _AudioFolderGroup? activeFolder,
    required _AudioPlaylistView? activePlaylist,
    required bool inSelection,
  }) {
    final bottomPad = (audioState.activeTrack != null ? 290 : 116) +
        MediaQuery.paddingOf(context).bottom;

    // 1. Audio Folder Detail View
    if (activeFolder != null) {
      return _buildTrackList(
        context: context,
        l10n: l10n,
        accent: accent,
        tracks: activeFolder.tracks,
        audioState: audioState,
        audioNotifier: audioNotifier,
        inSelection: inSelection,
        bottomPad: bottomPad,
      );
    }

    // 2. Audio Playlist Detail View (Reorderable + Play All + Shuffle)
    if (activePlaylist != null) {
      final pl = activePlaylist.playlist;
      final tracks = activePlaylist.tracks;
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: tracks.isEmpty
                        ? null
                        : () => audioNotifier.playTrack(
                              tracks.first,
                              engineFactory: widget.engineFactory,
                              queue: tracks,
                              startIndex: 0,
                            ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(
                      l10n.playlistPlayAll,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: OHPalette.textPrimary,
                      side: const BorderSide(color: OHPalette.borderHairline),
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: tracks.isEmpty
                        ? null
                        : () => _playAudioPlaylistShuffled(tracks),
                    icon: Icon(Icons.shuffle_rounded, size: 18, color: accent),
                    label: Text(
                      l10n.playlistShuffleAll,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: tracks.isEmpty
                ? Center(
                    child: Text(
                      l10n.playlistItemsEmpty,
                      style: const TextStyle(color: OHPalette.textSecondary),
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

    // 3. Audio Folders Tab
    if (_activeTab == _AudioSectionTab.folders) {
      if (folderGroups.isEmpty) {
        return _buildEmptyState(context, l10n);
      }
      final isRtl = Directionality.of(context) == TextDirection.rtl;
      return RefreshIndicator(
        color: accent,
        backgroundColor: OHPalette.surfaceCard,
        onRefresh: _checkAndLoad,
        child: ListView.separated(
          padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
          itemCount: folderGroups.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (ctx, idx) {
            final group = folderGroups[idx];
            return Material(
              color: OHPalette.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: OHPalette.borderHairline),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _selectedFolderId = group.folderId),
                child: Padding(
                  padding: const EdgeInsets.all(12),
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
                            Text(
                              group.folderName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${l10n.audioTracksCountPlural(group.tracks.length)} · ${Formatters.formatFileSize(group.totalSizeBytes)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: OHPalette.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.playlistPlayAll,
                        onPressed: () => audioNotifier.playTrack(
                          group.tracks.first,
                          engineFactory: widget.engineFactory,
                          queue: group.tracks,
                          startIndex: 0,
                        ),
                        icon: Icon(Icons.play_arrow_rounded, color: accent),
                      ),
                      Icon(
                        isRtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: OHPalette.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    // 4. Audio Playlists Tab
    if (_activeTab == _AudioSectionTab.playlists) {
      if (playlistViews.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.queue_music_rounded, color: accent, size: 42),
                const SizedBox(height: 10),
                Text(
                  l10n.audioPlaylistEmpty,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: OHPalette.textSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.black,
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
        );
      }
      return ListView.separated(
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
        itemCount: playlistViews.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (ctx, idx) {
          final view = playlistViews[idx];
          return Material(
            color: OHPalette.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: OHPalette.borderHairline),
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
                      child: Icon(Icons.queue_music_rounded, color: accent),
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
                            style: const TextStyle(
                              color: OHPalette.textPrimary,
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
                            style: const TextStyle(
                              color: OHPalette.textSecondary,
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
                        icon: Icon(Icons.play_arrow_rounded, color: accent),
                      ),
                    PopupMenuButton<String>(
                      color: OHPalette.surfaceElevated,
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: OHPalette.textSecondary,
                      ),
                      onSelected: (act) {
                        if (act == 'rename') {
                          _renameAudioPlaylist(view.playlist);
                        } else if (act == 'delete') {
                          _deleteAudioPlaylist(view.playlist);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'rename',
                          child: Text(
                            l10n.audioPlaylistRename,
                            style:
                                const TextStyle(color: OHPalette.textPrimary),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            l10n.audioPlaylistDelete,
                            style: const TextStyle(color: OHPalette.cinemaRed),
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
      );
    }

    // 5. All Tracks Tab
    return _buildTrackList(
      context: context,
      l10n: l10n,
      accent: accent,
      tracks: visibleTracks,
      audioState: audioState,
      audioNotifier: audioNotifier,
      inSelection: inSelection,
      bottomPad: bottomPad,
    );
  }

  Widget _buildEmptyState(BuildContext context, AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.music_note_rounded,
              color: OHPalette.textMuted,
              size: 40,
            ),
            const SizedBox(height: 8),
            Text(
              (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
                  ? l10n.iosAudioEmptyHint
                  : l10n.audioEmpty,
              textAlign: TextAlign.center,
              style: const TextStyle(color: OHPalette.textSecondary),
            ),
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) ...[
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: OHPalette.pureWhite,
                  foregroundColor: Colors.black,
                ),
                onPressed: () async {
                  final count = await ref
                      .read(mediaSourceServiceProvider)
                      .importFilesToIosDocuments();
                  if (count > 0 && mounted) {
                    await _checkAndLoad();
                  }
                },
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(l10n.iosImportFiles),
              ),
            ],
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
    required AudioPlaybackState audioState,
    required AudioPlaybackNotifier audioNotifier,
    required bool inSelection,
    required double bottomPad,
  }) {
    if (tracks.isEmpty) {
      return _buildEmptyState(context, l10n);
    }
    return RefreshIndicator(
      color: accent,
      backgroundColor: OHPalette.surfaceCard,
      onRefresh: _checkAndLoad,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad),
        itemCount: tracks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (ctx, idx) => _buildTrackCard(
          context: ctx,
          l10n: l10n,
          accent: accent,
          track: tracks[idx],
          tracks: tracks,
          index: idx,
          audioState: audioState,
          audioNotifier: audioNotifier,
          inSelection: inSelection,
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
    required AudioPlaybackState audioState,
    required AudioPlaybackNotifier audioNotifier,
    required bool inSelection,
    Playlist? playlistForRemoval,
    int? dragIndex,
  }) {
    final isCurrent = audioState.activeTrack?.contentUri == track.contentUri;
    final isSelected = _selectionCtrl.isSelected(track.contentUri);
    final hist = _audioHistoryByUri[track.contentUri];
    final progress = (hist != null && !hist.isCompleted && hist.durationMs > 0)
        ? (hist.lastPositionMs / hist.durationMs).clamp(0.0, 1.0)
        : 0.0;
    final folderLabel = _folderNameFor(track, l10n);
    final metaLine = [
      _localizedArtist(track, l10n),
      if (folderLabel.isNotEmpty) folderLabel,
      Formatters.ltrIsolate(track.formatBadge),
      Formatters.ltrIsolate(Formatters.formatDurationMs(track.durationMs)),
      if (track.sizeBytes > 0) Formatters.formatFileSize(track.sizeBytes),
    ].join(' · ');

    return Material(
      color: isSelected
          ? accent.withValues(alpha: 0.20)
          : (isCurrent ? accent.withValues(alpha: 0.14) : OHPalette.surfaceCard),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected || isCurrent
              ? accent.withValues(alpha: 0.65)
              : OHPalette.borderHairline,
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
                        color: isSelected ? accent : OHPalette.textMuted,
                        size: 22,
                      ),
                    ),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isCurrent ? accent : OHPalette.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isCurrent && audioState.isPlaying
                          ? Icons.pause_rounded
                          : Icons.music_note_rounded,
                      color: isCurrent ? Colors.black : accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isCurrent ? accent : OHPalette.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          metaLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!inSelection && playlistForRemoval != null) ...[
                    IconButton(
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
                      icon: const Icon(
                        Icons.close_rounded,
                        color: OHPalette.textSecondary,
                        size: 18,
                      ),
                    ),
                    if (dragIndex != null)
                      ReorderableDragStartListener(
                        index: dragIndex,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.drag_handle_rounded,
                            color: OHPalette.textMuted,
                            size: 20,
                          ),
                        ),
                      ),
                  ] else if (!inSelection)
                    IconButton(
                      tooltip: l10n.actionMore,
                      onPressed: () => showMediaActionsSheet(
                        context,
                        title: track.title,
                        subtitle:
                            '${_localizedArtist(track, l10n)} · ${_localizedAlbum(track, l10n)}',
                        actionContext: MediaActionContext.audio,
                        onAction: (act) =>
                            _handleTrackAction(track, act, tracks, index),
                      ),
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: OHPalette.textSecondary,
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
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniAudioPlayer({
    required BuildContext context,
    required AppLocalizations l10n,
    required Color accent,
    required AudioPlaybackState audioState,
    required AudioPlaybackNotifier audioNotifier,
    required AudioItem activeTrack,
  }) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final positionMs = audioState.positionMs;
    final durationMs = audioState.durationMs;
    final speed = audioState.speed;
    final isPlaying = audioState.isPlaying;
    final effectiveDurationMs =
        durationMs > 0 ? durationMs : activeTrack.durationMs;
    final displayFrac = _isScrubbing
        ? _scrubFraction.clamp(0.0, 1.0)
        : (effectiveDurationMs > 0
            ? (positionMs / effectiveDurationMs).clamp(0.0, 1.0)
            : 0.0);
    final displayPosMs = _isScrubbing && effectiveDurationMs > 0
        ? (_scrubFraction * effectiveDurationMs).round()
        : positionMs;

    return Positioned(
      left: 16,
      right: 16,
      bottom: 96 + bottomInset,
      child: Material(
        color: OHPalette.surfaceElevated,
        elevation: 16,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => FullAudioPlayerSheet.show(
            context,
            engineFactory: widget.engineFactory,
            onOpenSleepTimer: () => _showAudioSleepTimerSheet(
              context,
              l10n,
              accent,
              audioState,
              audioNotifier,
            ),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: OHPalette.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.55)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: Track Info + Speed + Close
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: accent,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeTrack.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: OHPalette.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          Formatters.ltrIsolate(
                            '${Formatters.formatDurationMs(displayPosMs)} / ${Formatters.formatDurationMs(effectiveDurationMs)}',
                          ),
                          style: TextStyle(
                            color: accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: speed > 1.01
                        ? accent.withValues(alpha: 0.22)
                        : Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(50),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(50),
                      onTap: audioNotifier.cycleSpeed,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 34),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          Formatters.ltrIsolate(
                            speed % 1 == 0 ? '${speed.toInt()}.0x' : '${speed}x',
                          ),
                          style: TextStyle(
                            color: speed > 1.01 ? accent : Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: l10n.audioCloseTooltip,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    onPressed: audioNotifier.stopAndClear,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: OHPalette.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
              if (effectiveDurationMs > 0)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      thumbColor: Colors.white,
                      activeTrackColor: accent,
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 6,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 12,
                      ),
                    ),
                    child: Slider(
                      value: displayFrac,
                      onChangeStart: (frac) {
                        setState(() {
                          _isScrubbing = true;
                          _scrubFraction = frac;
                        });
                      },
                      onChanged: (frac) {
                        setState(() => _scrubFraction = frac);
                      },
                      onChangeEnd: (frac) {
                        final target = (frac * effectiveDurationMs).round();
                        setState(() => _isScrubbing = false);
                        audioNotifier.seekTo(target);
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 2),
              // Row 3: Centered Transport Bar (Prev · -10s · Play/Pause · +10s · Next)
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _AudioCircleBtn(
                      icon: Icons.skip_previous_rounded,
                      tooltip: l10n.audioPreviousTooltip,
                      size: 38,
                      iconSize: 21,
                      onTap: (audioState.hasPrevious || positionMs > 4000)
                          ? () => audioNotifier.skipToPrevious(
                                engineFactory: widget.engineFactory,
                              )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(50),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(50),
                        onTap: () => audioNotifier.seekRelative(
                          -widget.skipBackwardSeconds * 1000,
                        ),
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: 38,
                            minWidth: 50,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            Formatters.ltrIsolate(
                              '-${widget.skipBackwardSeconds}s',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    _AudioCircleBtn(
                      icon: isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      tooltip: isPlaying ? l10n.a11yPause : l10n.a11yPlay,
                      size: 44,
                      iconSize: 26,
                      primary: true,
                      onTap: audioNotifier.togglePlayPause,
                    ),
                    const SizedBox(width: 12),
                    Material(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(50),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(50),
                        onTap: () => audioNotifier.seekRelative(
                          widget.skipForwardSeconds * 1000,
                        ),
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: 38,
                            minWidth: 50,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            Formatters.ltrIsolate(
                              '+${widget.skipForwardSeconds}s',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    _AudioCircleBtn(
                      icon: Icons.skip_next_rounded,
                      tooltip: l10n.audioNextTooltip,
                      size: 38,
                      iconSize: 21,
                      onTap: audioState.hasNext
                          ? () => audioNotifier.skipToNext(
                                engineFactory: widget.engineFactory,
                              )
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Row 4: Podcast & Queue Utility Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _MiniToolChip(
                      icon: Icons.queue_music_rounded,
                      label: Formatters.ltrIsolate(
                        '${audioState.queue.length}',
                      ),
                      onTap: () => AudioQueueSheet.show(
                        context,
                        engineFactory: widget.engineFactory,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MiniToolChip(
                      icon: Icons.bedtime_rounded,
                      label: audioState.hasSleepTimer
                          ? _formatSleepLabel(audioState, l10n)
                          : null,
                      active: audioState.hasSleepTimer,
                      onTap: () => _showAudioSleepTimerSheet(
                        context,
                        l10n,
                        accent,
                        audioState,
                        audioNotifier,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MiniToolChip(
                      icon: Icons.bookmark_add_rounded,
                      onTap: () => AudioBookmarksSheet.show(
                        context,
                        track: activeTrack,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MiniToolChip(
                      icon: Icons.graphic_eq_rounded,
                      label: l10n.audioSkipSilence,
                      active: audioState.skipSilenceEnabled,
                      onTap: audioNotifier.toggleSkipSilence,
                    ),
                  ],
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

class _AudioTabChip extends StatelessWidget {
  const _AudioTabChip({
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
    return Material(
      color: selected ? accent : OHPalette.surfaceCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : OHPalette.borderHairline,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.black : OHPalette.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(
              color: OHPalette.textSecondary,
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
            style: const TextStyle(
              color: OHPalette.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _AudioCircleBtn extends StatelessWidget {
  const _AudioCircleBtn({
    required this.icon,
    required this.size,
    required this.iconSize,
    this.tooltip,
    this.primary = false,
    this.onTap,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final String? tooltip;
  final bool primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final enabled = onTap != null;
    final bg = primary
        ? accent
        : Colors.white.withValues(alpha: enabled ? 0.12 : 0.05);
    final fg = primary
        ? Colors.black
        : (enabled ? OHPalette.textPrimary : OHPalette.textMuted);
    final button = Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: iconSize, color: fg),
        ),
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

class _MiniToolChip extends StatelessWidget {
  const _MiniToolChip({
    required this.icon,
    this.label,
    this.active = false,
    this.onTap,
  });

  final IconData icon;
  final String? label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final enabled = onTap != null;
    final fg = !enabled
        ? OHPalette.textMuted
        : (active ? accent : OHPalette.textPrimary);
    return Material(
      color: active
          ? accent.withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              if (label != null && label!.isNotEmpty) ...[
                const SizedBox(width: 5),
                Text(
                  label!,
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
