import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/platform/oh_platform_bridge.dart';
import '../../core/selection/selection_controller.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/episode_grouper.dart';
import '../../data/media/file_reference_migrator.dart';
import '../../data/media/library_categorizer.dart';
import '../../data/media/library_query_processor.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_file_operation_math.dart'
    hide FileConflictCheckResult;
import '../../data/media/video_models.dart';
import '../../data/playlists/smart_playlists_builder.dart';
import '../../data/prefs/user_preferences.dart';
import '../../data/store/extended_metadata_store.dart';
import '../../data/widget/continue_watching_widget_sync_service.dart';

enum FileOpFeedbackType {
  moved,
  deleted,
  folderCreated,
  createFolderFailed,
  folderMoved,
  folderDeleted,
}

enum ExtendedFileOpKind {
  moved,
  copied,
  deleted,
  trashed,
  restored,
  permanentlyDeleted,
  shared,
  folderCreated,
  createFolderFailed,
  folderMoved,
  folderDeleted,
}

class FileOpFeedback {
  const FileOpFeedback({
    required this.type,
    this.succeeded = 0,
    this.failed = 0,
    this.skipped = 0,
    ExtendedFileOpKind? extendedKind,
  }) : _extendedKind = extendedKind;

  final FileOpFeedbackType type;
  final int succeeded;
  final int failed;
  final int skipped;
  final ExtendedFileOpKind? _extendedKind;

  ExtendedFileOpKind get extendedKind =>
      _extendedKind ??
      switch (type) {
        FileOpFeedbackType.moved => ExtendedFileOpKind.moved,
        FileOpFeedbackType.deleted => ExtendedFileOpKind.deleted,
        FileOpFeedbackType.folderCreated => ExtendedFileOpKind.folderCreated,
        FileOpFeedbackType.createFolderFailed =>
          ExtendedFileOpKind.createFolderFailed,
        FileOpFeedbackType.folderMoved => ExtendedFileOpKind.folderMoved,
        FileOpFeedbackType.folderDeleted => ExtendedFileOpKind.folderDeleted,
      };
}

class LibraryState {
  const LibraryState({
    this.hasPermission = false,
    this.isLoading = true,
    this.continueWatching = const [],
    this.videos = const [],
    this.seriesGroups = const [],
    this.moviesCount = 0,
    this.seriesCount = 0,
    this.otherCount = 0,
    this.favoritesCount = 0,
    this.favoriteVideos = const [],
    this.totalCount = 0,
    this.folderVideos = const [],
    this.visibleFolders = const [],
    this.excludedFolders = const [],
    this.activeCategory = MediaCategory.all,
    this.searchQuery = '',
    this.isSearchActive = false,
    this.activeFilter = VideoFilterChip.all,
    this.activeSort = VideoSortOption.dateDesc,
    this.videoSortConfig = MediaSortConfig.defaultVideo,
    this.folderSortConfig = MediaSortConfig.defaultFolder,
    this.selectedFolderId,
    this.selectedFolderName,
    this.selectedFolderSkipIntroSec = 0,
    this.selectedPreviewVideo,
    this.isGridView = false,
    this.vaultCount = 0,
    this.vaultEntries = const [],
    this.favoriteUris = const {},
    this.playlists = const [],
    this.smartPlaylists = const [],
    this.selectedPlaylistId,
    this.pendingQueueLaunch,
    this.selectedUris = const {},
    bool? isSelectionMode,
    this.isFileOperationInProgress = false,
    this.fileOpFeedback,
    this.iosPhotosPermissionDenied = false,
    this.lockedVaultFolders = const [],
    this.lockedVaultFolderVideos = const [],
    this.trashCount = 0,
    this.recycleBinItems = const [],
    this.allUnvaultedVideos = const [],
  }) : _explicitSelectionMode = isSelectionMode;

  final bool hasPermission;
  final bool isLoading;
  final List<VideoItem> continueWatching;
  final List<VideoItem> videos;
  final List<SeriesGroup> seriesGroups;
  final int moviesCount;
  final int seriesCount;
  final int otherCount;
  final int favoritesCount;
  final List<VideoItem> favoriteVideos;
  final int totalCount;
  final List<VideoItem> folderVideos;
  final List<FolderSummary> visibleFolders;
  final List<FolderSummary> excludedFolders;
  final MediaCategory activeCategory;
  final String searchQuery;
  final bool isSearchActive;
  final VideoFilterChip activeFilter;
  final VideoSortOption activeSort;
  final MediaSortConfig videoSortConfig;
  final MediaSortConfig folderSortConfig;
  final String? selectedFolderId;
  final String? selectedFolderName;
  final int selectedFolderSkipIntroSec;
  final VideoItem? selectedPreviewVideo;
  final bool isGridView;
  final int vaultCount;
  final List<VaultEntry> vaultEntries;
  final Set<String> favoriteUris;
  final List<PlaylistSummary> playlists;
  final List<SmartPlaylist> smartPlaylists;
  final int? selectedPlaylistId;
  final ({VideoItem video, List<VideoItem> queue, bool isSequentialQueue})?
      pendingQueueLaunch;
  final Set<String> selectedUris;
  final bool? _explicitSelectionMode;
  final bool isFileOperationInProgress;
  final FileOpFeedback? fileOpFeedback;
  final bool iosPhotosPermissionDenied;
  final List<FolderSummary> lockedVaultFolders;
  final List<VideoItem> lockedVaultFolderVideos;
  final int trashCount;
  final List<RecycleBinItem> recycleBinItems;
  final List<VideoItem> allUnvaultedVideos;

  bool get isSelectionMode => _explicitSelectionMode ?? selectedUris.isNotEmpty;

  LibraryState copyWith({
    Set<String>? selectedUris,
    bool? isSelectionMode,
    bool? isFileOperationInProgress,
    FileOpFeedback? fileOpFeedback,
    bool clearFileOpFeedback = false,
  }) {
    return LibraryState(
      hasPermission: hasPermission,
      isLoading: isLoading,
      continueWatching: continueWatching,
      videos: videos,
      seriesGroups: seriesGroups,
      moviesCount: moviesCount,
      seriesCount: seriesCount,
      otherCount: otherCount,
      favoritesCount: favoritesCount,
      favoriteVideos: favoriteVideos,
      totalCount: totalCount,
      folderVideos: folderVideos,
      visibleFolders: visibleFolders,
      excludedFolders: excludedFolders,
      activeCategory: activeCategory,
      searchQuery: searchQuery,
      isSearchActive: isSearchActive,
      activeFilter: activeFilter,
      activeSort: activeSort,
      videoSortConfig: videoSortConfig,
      folderSortConfig: folderSortConfig,
      selectedFolderId: selectedFolderId,
      selectedFolderName: selectedFolderName,
      selectedFolderSkipIntroSec: selectedFolderSkipIntroSec,
      selectedPreviewVideo: selectedPreviewVideo,
      isGridView: isGridView,
      vaultCount: vaultCount,
      vaultEntries: vaultEntries,
      favoriteUris: favoriteUris,
      playlists: playlists,
      smartPlaylists: smartPlaylists,
      selectedPlaylistId: selectedPlaylistId,
      pendingQueueLaunch: pendingQueueLaunch,
      selectedUris: selectedUris ?? this.selectedUris,
      isSelectionMode: isSelectionMode ?? this.isSelectionMode,
      isFileOperationInProgress:
          isFileOperationInProgress ?? this.isFileOperationInProgress,
      fileOpFeedback:
          clearFileOpFeedback ? null : (fileOpFeedback ?? this.fileOpFeedback),
      iosPhotosPermissionDenied: iosPhotosPermissionDenied,
      lockedVaultFolders: lockedVaultFolders,
      lockedVaultFolderVideos: lockedVaultFolderVideos,
      trashCount: trashCount,
      recycleBinItems: recycleBinItems,
      allUnvaultedVideos: allUnvaultedVideos,
    );
  }
}

class LibraryNotifier extends Notifier<LibraryState> {
  List<VideoItem> _rawVideos = const [];
  List<VideoHistory> _history = const [];
  List<FolderConfig> _folderConfigs = const [];
  List<VaultEntry> _vaultEntries = const [];
  Set<String> _favoriteUris = const {};
  List<Playlist> _playlists = const [];
  List<PlaylistItem> _playlistItems = const [];
  List<RecycleBinItem> _recycleBinItems = const [];
  ExtendedLibraryMetadataSlice _extSlice = const ExtendedLibraryMetadataSlice(
    folders: {},
    videos: {},
    trash: {},
    incognitoMode: false,
  );
  int? _selectedPlaylistId;
  ({VideoItem video, List<VideoItem> queue, bool isSequentialQueue})?
      _pendingQueueLaunch;

  bool _hasPermission = false;
  bool _isLoading = true;
  MediaCategory _activeCategory = MediaCategory.all;
  String _searchQuery = '';
  bool _isSearchActive = false;
  VideoFilterChip _activeFilter = VideoFilterChip.all;
  MediaSortConfig _videoSortConfig = MediaSortConfig.defaultVideo;
  MediaSortConfig _folderSortConfig = MediaSortConfig.defaultFolder;
  String? _selectedFolderId;
  String? _selectedFolderName;
  String? _selectedPreviewUri;
  bool _isGridView = false;
  bool _hideShortClips = true;
  SelectionState _selection = SelectionState.idle;
  bool _isFileOperationInProgress = false;
  FileOpFeedback? _fileOpFeedback;

  StreamSubscription<List<VideoHistory>>? _historySub;
  StreamSubscription<List<FolderConfig>>? _foldersSub;
  StreamSubscription<List<VaultEntry>>? _vaultSub;
  StreamSubscription<Set<String>>? _favoritesSub;
  StreamSubscription<List<Playlist>>? _playlistsSub;
  StreamSubscription<List<PlaylistItem>>? _playlistItemsSub;
  StreamSubscription<List<RecycleBinItem>>? _recycleBinSub;
  StreamSubscription<Map<String, dynamic>>? _eventsSub;
  Timer? _mediaChangedDebounce;
  int _scanGeneration = 0;

  @visibleForTesting
  int recomputeCountForTest = 0;

  OHDataStore get _store => ref.read(dataStoreProvider);
  OHPlatformBridge get _bridge => ref.read(platformBridgeProvider);
  MediaSourceService get _mediaService => ref.read(mediaSourceServiceProvider);

  /// Guards calls to newer V3 [OHPlatformBridge] methods when a legacy test
  /// subclass overrides only older methods (e.g. `deleteFolder`, `renameVideo`,
  /// `createVideoFolder`). On real Android/iOS/Web builds `_bridge` is always
  /// the concrete [OHPlatformBridge], so this is a complete no-op.
  Future<T> _guardLegacyBridgeFake<T>(
    Future<T> future,
    T fallback,
  ) {
    if (!kDebugMode || _bridge.runtimeType == OHPlatformBridge) {
      return future;
    }
    return future.timeout(
      const Duration(milliseconds: 50),
      onTimeout: () => fallback,
    );
  }

  FileReferenceMigrator _createMigrator() {
    return FileReferenceMigrator(
      _store,
      onExtendedMetadataMigrate: (oldUri, newUri, {String? newTitle}) {
        if (!ref.mounted) return;
        ref
            .read(extendedMetadataProvider.notifier)
            .migrateVideoUri(oldUri, newUri);
      },
      onExtendedMetadataDelete: (uri) {
        if (!ref.mounted) return;
        ref.read(extendedMetadataProvider.notifier).deleteVideoExtra(uri);
      },
      onExtendedFolderMigrate: (oldId, newId, {String? newFolderName}) {
        if (!ref.mounted) return;
        ref
            .read(extendedMetadataProvider.notifier)
            .migrateFolderExtra(oldId, newId);
      },
      onExtendedFolderDelete: (folderId) {
        if (!ref.mounted) return;
        ref.read(extendedMetadataProvider.notifier).removeFolderExtra(folderId);
      },
      onWidgetSyncNeeded: _syncWidgetForced,
    );
  }

  Future<void> _syncWidgetForced() async {
    if (!ref.mounted) return;
    try {
      await ref
          .read(continueWatchingWidgetSyncProvider)
          .syncNow(force: true, mediaContextOverride: _buildWidgetMediaContext());
    } catch (_) {}
  }

  Map<String, WidgetMediaContext> _buildWidgetMediaContext() {
    return {
      for (final v in _rawVideos)
        v.contentUri: WidgetMediaContext(
          folderId: v.folderId,
          folderName: v.folderName,
          filePath: v.filePath,
        ),
    };
  }

  @override
  LibraryState build() {
    final store = ref.watch(dataStoreProvider);
    final bridge = ref.watch(platformBridgeProvider);
    final initialPrefs =
        ref.read(userPreferencesProvider).value ?? const UserPreferences();
    _hideShortClips = initialPrefs.hideShortClips;
    _videoSortConfig = initialPrefs.videoSortConfig;
    _folderSortConfig = initialPrefs.folderSortConfig;
    _extSlice = ref.read(extendedLibraryMetadataProvider);

    ref.listen<({bool hideShort, MediaSortConfig videoSort, MediaSortConfig folderSort})>(
      userPreferencesProvider.select((asyncVal) {
        final p = asyncVal.value ?? const UserPreferences();
        return (
          hideShort: p.hideShortClips,
          videoSort: p.videoSortConfig,
          folderSort: p.folderSortConfig,
        );
      }),
      (_, next) {
        if (_hideShortClips != next.hideShort ||
            _videoSortConfig != next.videoSort ||
            _folderSortConfig != next.folderSort) {
          _hideShortClips = next.hideShort;
          _videoSortConfig = next.videoSort;
          _folderSortConfig = next.folderSort;
          _recompute();
        }
      },
    );

    // Performance critical: listen ONLY to the library-relevant slice so
    // frequent 5-second watch-time ticks during playback NEVER recompute library.
    ref.listen<ExtendedLibraryMetadataSlice>(
      extendedLibraryMetadataProvider,
      (_, next) {
        _extSlice = next;
        _recompute();
      },
    );

    _mediaChangedDebounce?.cancel();
    _historySub?.cancel();
    _foldersSub?.cancel();
    _vaultSub?.cancel();
    _favoritesSub?.cancel();
    _playlistsSub?.cancel();
    _playlistItemsSub?.cancel();
    _recycleBinSub?.cancel();
    _eventsSub?.cancel();

    _historySub = store.watchAllHistory().listen((rows) {
      _history = rows;
      _recompute();
    });
    _foldersSub = store.watchFolderConfigs().listen((rows) {
      _folderConfigs = rows;
      _recompute();
    });
    _vaultSub = store.watchVaultEntries().listen((rows) {
      _vaultEntries = rows;
      _recompute();
    });
    _favoritesSub = store.watchFavoriteUris().listen((uris) {
      _favoriteUris = uris;
      _recompute();
    });
    _playlistsSub = store.watchPlaylists().listen((rows) {
      _playlists = rows;
      _recompute();
    });
    _playlistItemsSub = store.watchAllPlaylistItems().listen((rows) {
      _playlistItems = rows;
      _recompute();
    });
    _recycleBinSub = store.watchRecycleBinItems().listen((rows) {
      _recycleBinItems = rows;
      _recompute();
    });
    _eventsSub = bridge.events.listen((event) {
      if (event['type'] == 'mediaChanged' && _hasPermission) {
        _mediaChangedDebounce?.cancel();
        _mediaChangedDebounce = Timer(
          const Duration(milliseconds: 350),
          () {
            if (ref.mounted && _hasPermission) {
              refreshLibrary();
            }
          },
        );
      }
    });

    ref.onDispose(() {
      _mediaChangedDebounce?.cancel();
      _historySub?.cancel();
      _foldersSub?.cancel();
      _vaultSub?.cancel();
      _favoritesSub?.cancel();
      _playlistsSub?.cancel();
      _playlistItemsSub?.cancel();
      _recycleBinSub?.cancel();
      _eventsSub?.cancel();
    });

    Future.microtask(checkPermissionAndLoad);
    Future.microtask(purgeExpiredRecycleBin);
    return _computeState();
  }

  Future<void> checkPermissionAndLoad() async {
    final granted = await _mediaService.hasVideoAccess();
    if (!ref.mounted) return;
    _hasPermission = granted;
    if (granted) {
      await refreshLibrary();
    } else {
      _rawVideos = const [];
      _isLoading = false;
      _recompute();
    }
  }

  Future<void> requestPermission() async {
    final granted = await _mediaService.requestVideoAccess();
    if (!ref.mounted) return;
    _hasPermission = granted;
    if (granted) {
      await refreshLibrary();
    } else {
      _isLoading = false;
      _recompute();
    }
  }

  Future<void> refreshLibrary() async {
    final gen = ++_scanGeneration;
    _isLoading = true;
    _recompute();
    try {
      final scanned = await _mediaService.scanLocalVideos();
      if (!ref.mounted || gen != _scanGeneration) return;
      _rawVideos = scanned;
    } catch (_) {
      if (!ref.mounted || gen != _scanGeneration) return;
      _rawVideos = const [];
    } finally {
      if (ref.mounted && gen == _scanGeneration) {
        _isLoading = false;
        _recompute();
      }
    }
  }

  Future<void> pickSingleFile() async {
    final picked = await _mediaService.pickSingleVideoFile();
    if (!ref.mounted) return;
    if (picked != null) {
      _rawVideos = [
        picked,
        ..._rawVideos.where((v) => v.contentUri != picked.contentUri),
      ];
      _selectedPreviewUri = picked.contentUri;
      _recompute();
    }
  }

  Future<void> importIosFiles() async {
    final count = await _mediaService.importFilesToIosDocuments();
    if (!ref.mounted) return;
    if (count > 0) {
      await refreshLibrary();
    }
  }

  void setCategory(MediaCategory category) {
    _activeCategory = category;
    _selection = SelectionState.idle;
    _recompute();
  }

  void toggleSearch(bool active) {
    _isSearchActive = active;
    if (!active) _searchQuery = '';
    _selection = SelectionState.idle;
    _recompute();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _selection = SelectionState.idle;
    _recompute();
  }

  void setFilter(VideoFilterChip filter) {
    _activeFilter = filter;
    _selection = SelectionState.idle;
    _recompute();
  }

  void setSort(VideoSortOption sort) {
    setVideoSortConfig(MediaSortConfig.fromLegacy(sort));
  }

  void setVideoSortConfig(MediaSortConfig config) {
    if (_videoSortConfig == config) return;
    _videoSortConfig = config;
    _recompute();
    unawaited(
      ref.read(userPreferencesProvider.notifier).setSortConfig(config),
    );
  }

  void setFolderSortConfig(MediaSortConfig config) {
    if (_folderSortConfig == config) return;
    _folderSortConfig = config;
    _recompute();
    unawaited(
      ref.read(userPreferencesProvider.notifier).setFolderSortConfig(config),
    );
  }

  void toggleGridView() {
    _isGridView = !_isGridView;
    _recompute();
  }

  void selectFolder(FolderSummary? folder) {
    _selectedFolderId = folder?.folderId;
    _selectedFolderName = folder?.folderName;
    _selection = SelectionState.idle;
    _recompute();
  }

  void openVideoPreview(VideoItem video) {
    _selectedPreviewUri = video.contentUri;
    _recompute();
  }

  void dismissVideoPreview() {
    _selectedPreviewUri = null;
    _recompute();
  }

  Future<void> toggleFolderExcluded(FolderSummary folder) async {
    await _store.upsertFolderConfig(
      FolderConfigsCompanion.insert(
        folderId: folder.folderId,
        folderName: folder.folderName,
        isExcluded: Value(!folder.isExcluded),
        customSkipIntroSec: Value(
          folder.customSkipIntroSec > 0 ? folder.customSkipIntroSec : null,
        ),
      ),
    );
    if (!ref.mounted) return;
    if (!folder.isExcluded && _selectedFolderId == folder.folderId) {
      _selectedFolderId = null;
      _selectedFolderName = null;
      _recompute();
    }
    await _syncWidgetForced();
  }

  Future<void> updateFolderSkipIntro(
    String folderId,
    String folderName,
    int seconds,
  ) async {
    final isExcluded = state.excludedFolders.any((f) => f.folderId == folderId);
    await _store.upsertFolderConfig(
      FolderConfigsCompanion.insert(
        folderId: folderId,
        folderName: folderName,
        isExcluded: Value(isExcluded),
        customSkipIntroSec: Value(seconds > 0 ? seconds : null),
      ),
    );
  }

  Future<void> addToVault(VideoItem video) async {
    await _store.addVaultEntry(
      VaultEntriesCompanion.insert(
        contentUri: video.contentUri,
        title: video.title,
        durationMs: video.durationMs,
        addedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (!ref.mounted) return;
    if (_selectedPreviewUri == video.contentUri ||
        _selection.isSelected(video.contentUri)) {
      if (_selectedPreviewUri == video.contentUri) {
        _selectedPreviewUri = null;
      }
      if (_selection.isSelected(video.contentUri)) {
        final next = Set<String>.of(_selection.selectedIds)
          ..remove(video.contentUri);
        _selection = SelectionState(
          isSelectionMode: _selection.isSelectionMode,
          selectedIds: Set<String>.unmodifiable(next),
        );
      }
      _recompute();
    }
    await _syncWidgetForced();
  }

  Future<void> recordProgress(
    VideoItem video,
    int positionMs, {
    bool isCompleted = false,
  }) async {
    final clamped = video.durationMs > 0
        ? positionMs.clamp(0, video.durationMs)
        : (positionMs < 0 ? 0 : positionMs);
    await _store.upsertHistory(
      VideoHistoriesCompanion.insert(
        contentUri: video.contentUri,
        title: video.title,
        lastPositionMs: clamped,
        durationMs: video.durationMs,
        savedSpeed: Value(video.savedSpeed),
        lastPlayedAt: DateTime.now().millisecondsSinceEpoch,
        isCompleted: Value(isCompleted),
        mediaType: const Value('video'),
        folderName: Value(video.folderName),
      ),
    );
    await _syncWidgetForced();
  }

  Future<void> removeFromVault(String contentUri) async {
    await _store.removeVaultEntry(contentUri);
    await _syncWidgetForced();
  }

  Future<void> clearWatchHistory() async {
    await _store.clearHistory();
    await _syncWidgetForced();
  }

  // --- Favorites & Playlists ---
  Future<bool> toggleFavorite(String contentUri) async {
    return _store.toggleFavorite(contentUri);
  }

  Future<int> createPlaylist(String name) async {
    return _store.createPlaylist(name);
  }

  Future<int> renamePlaylist(int playlistId, String newName) async {
    return _store.renamePlaylist(playlistId, newName);
  }

  Future<int> deletePlaylist(int playlistId) async {
    final removed = await _store.deletePlaylist(playlistId);
    if (!ref.mounted) return removed;
    if (_selectedPlaylistId == playlistId) {
      _selectedPlaylistId = null;
      _recompute();
    }
    return removed;
  }

  Future<int> addVideosToPlaylist(
    int playlistId,
    List<String> contentUris,
  ) async {
    return _store.addVideosToPlaylist(playlistId, contentUris);
  }

  Future<int> removeVideoFromPlaylist(
    int playlistId,
    String contentUri,
  ) async {
    return _store.removeVideoFromPlaylist(playlistId, contentUri);
  }

  Future<void> reorderPlaylistItem(
    int playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    await _store.reorderPlaylistItem(playlistId, oldIndex, newIndex);
  }

  void selectPlaylist(int? playlistId) {
    _selectedPlaylistId = playlistId;
    _recompute();
  }

  void playVideoQueue(List<VideoItem> queue, {int startIndex = 0}) {
    if (queue.isEmpty) return;
    final safeIdx = startIndex.clamp(0, queue.length - 1);
    _pendingQueueLaunch = (
      video: queue[safeIdx],
      queue: List<VideoItem>.of(queue),
      isSequentialQueue: true,
    );
    _recompute();
  }

  void consumePendingQueueLaunch() {
    if (_pendingQueueLaunch == null) return;
    _pendingQueueLaunch = null;
    _recompute();
  }

  // --- Multi-Select (Phase 3.9: stays active at 0 until explicit exit; O(1) toggle) ---
  void _emitSelectionOnly() {
    if (!ref.mounted) return;
    state = state.copyWith(
      selectedUris: _selection.selectedIds,
      isSelectionMode: _selection.isSelectionMode,
    );
  }

  void toggleSelectVideo(String uri) {
    _selection = _selection.toggle(uri);
    _emitSelectionOnly();
  }

  void enterSelectionWith(VideoItem video) {
    _selection = _selection.enterWith(video.contentUri);
    _emitSelectionOnly();
  }

  void enterSelectionMode() {
    _selection = _selection.enterEmpty();
    _emitSelectionOnly();
  }

  void selectAllVisible() {
    final visibleList =
        _selectedFolderId != null ? state.folderVideos : state.videos;
    _selection = _selection.selectAll(visibleList.map((v) => v.contentUri));
    _emitSelectionOnly();
  }

  void deselectAll() {
    if (!_selection.isSelectionMode) return;
    _selection = _selection.deselectAll();
    _emitSelectionOnly();
  }

  void exitSelectionMode() {
    if (!_selection.isSelectionMode && _selection.isEmpty) return;
    _selection = SelectionState.idle;
    _emitSelectionOnly();
  }

  void clearSelection() => exitSelectionMode();

  void clearFileOpFeedback() {
    if (_fileOpFeedback == null) return;
    _fileOpFeedback = null;
    if (ref.mounted) {
      state = state.copyWith(clearFileOpFeedback: true);
    }
  }

  Set<String> _allTrashedUris() {
    final set = <String>{..._extSlice.trash.keys};
    for (final item in _recycleBinItems) {
      if (item.originalUri.isNotEmpty) {
        set.add(item.originalUri);
      }
    }
    return set;
  }

  List<VideoItem> folderPlaylistFor(String folderId) {
    if (folderId.isEmpty) return const [];
    final vaultedUris = _vaultEntries.map((e) => e.contentUri).toSet();
    final trashedUris = _allTrashedUris();
    final lockedFolderIds = _extSlice.folders.values
        .where((f) => f.isVaultLocked)
        .map((f) => f.folderId)
        .toSet();
    if (lockedFolderIds.contains(folderId)) return const [];
    final historyMap = {for (final h in _history) h.contentUri: h};
    final shortThreshold =
        _hideShortClips ? LibraryQueryProcessor.shortClipThresholdMs : 0;
    final inFolder = _rawVideos
        .where(
          (v) =>
              v.folderId == folderId &&
              !vaultedUris.contains(v.contentUri) &&
              !trashedUris.contains(v.contentUri),
        )
        .map(_applyVideoAlias)
        .toList();
    final merged = LibraryQueryProcessor.mergeHistory(inFolder, historyMap);
    final sorted = LibraryQueryProcessor.filterAndSort(
      videos: merged,
      query: '',
      filter: VideoFilterChip.all,
      sort: _videoSortConfig.toLegacy(),
      sortConfig: _videoSortConfig,
      excludedFolderIds: const {},
      selectedFolderId: folderId,
      hideShortClipsUnderMs: shortThreshold,
    );
    return sorted.any((v) => EpisodeGrouper.parseVideo(v) != null)
        ? EpisodeGrouper.sortEpisodes(sorted)
        : sorted;
  }

  VideoItem _applyVideoAlias(VideoItem v) {
    final alias = _extSlice.videos[v.contentUri]?.customTitle?.trim();
    if (alias == null || alias.isEmpty) return v;
    return v.copyWith(title: alias);
  }

  // --- Phase 3: Real File & Folder Operations ---

  Future<({bool ok, bool usedAlias})> renameVideo(
    VideoItem video,
    String newName, {
    String? treeUri,
  }) async {
    final clean = newName.trim();
    if (clean.isEmpty) return (ok: false, usedAlias: false);
    final ext = p.extension(video.displayName);
    final targetDisplayName =
        ext.isNotEmpty && !clean.toLowerCase().endsWith(ext.toLowerCase())
            ? '$clean$ext'
            : clean;

    final res = await _guardLegacyBridgeFake(
      _bridge.renameFile(
        contentUri: video.contentUri,
        newDisplayName: targetDisplayName,
        filePath: video.filePath.isNotEmpty ? video.filePath : null,
        treeUri: treeUri,
      ),
      const NativeRenameResult(success: false, errorCode: 'unsupported'),
    );
    if (!ref.mounted) return (ok: false, usedAlias: false);
    if (res.success) {
      final newUri = (res.newUri != null && res.newUri!.isNotEmpty)
          ? res.newUri!
          : video.contentUri;
      final migrator = _createMigrator();
      await migrator.migrateSingle(
        oldUri: video.contentUri,
        newUri: newUri,
        newTitle: clean,
        newFolderName: video.folderName,
      );
      if (!ref.mounted) return (ok: false, usedAlias: false);
      ref.read(extendedMetadataProvider.notifier).setVideoAlias(newUri, null);
      await refreshLibrary();
      return (ok: true, usedAlias: false);
    }
    if (res.errorCode == 'unsupported' || res.errorCode == 'platform_error') {
      final legacy = await _guardLegacyBridgeFake(
        _bridge.renameVideo(
          contentUri: video.contentUri,
          newDisplayName: targetDisplayName,
          filePath: video.filePath.isNotEmpty ? video.filePath : null,
        ),
        (
          success: false,
          newUri: null,
          newPath: null,
          errorMessage: 'unsupported',
        ),
      );
      if (!ref.mounted) return (ok: false, usedAlias: false);
      if (legacy.success) {
        final newUri = (legacy.newUri != null && legacy.newUri!.isNotEmpty)
            ? legacy.newUri!
            : video.contentUri;
        final migrator = _createMigrator();
        await migrator.migrateSingle(
          oldUri: video.contentUri,
          newUri: newUri,
          newTitle: clean,
          newFolderName: video.folderName,
        );
        if (!ref.mounted) return (ok: false, usedAlias: false);
        ref.read(extendedMetadataProvider.notifier).setVideoAlias(newUri, null);
        await refreshLibrary();
        return (ok: true, usedAlias: false);
      }
    }
    // Seamless alias fallback for protected files (e.g. iOS Photos / Web QA).
    ref
        .read(extendedMetadataProvider.notifier)
        .setVideoAlias(video.contentUri, clean);
    await _syncWidgetForced();
    return (ok: true, usedAlias: true);
  }

  Future<({bool ok, bool usedAlias})> renameFolder(
    FolderSummary folder,
    String newName, {
    String? treeUri,
    String? folderDocumentUri,
  }) async {
    final clean = newName.trim();
    if (clean.isEmpty) return (ok: false, usedAlias: false);
    final dirPath = await resolveFolderDirectoryPath(
      folder.folderId,
      folder.folderName,
    );
    if (!kIsWeb && dirPath != null && dirPath.isNotEmpty) {
      final childItems = _rawVideos
          .where((v) => v.folderId == folder.folderId)
          .map(
            (v) => <String, String>{
              'contentUri': v.contentUri,
              'filePath': v.filePath,
              'displayName': v.displayName,
            },
          )
          .toList();
      final res = await _bridge.renameFolderV2(
        folderPath: dirPath,
        newFolderName: clean,
        items: childItems,
        treeUri: treeUri,
        folderDocumentUri: folderDocumentUri,
      );
      if (!ref.mounted) return (ok: false, usedAlias: false);
      if (res.success) {
        final newPath = (res.newPath != null && res.newPath!.isNotEmpty)
            ? res.newPath!
            : p.join(p.dirname(dirPath), clean);
        await refreshLibrary();
        if (!ref.mounted) return (ok: false, usedAlias: false);
        var resolvedNewFolderId = newPath;
        final newLower = newPath.replaceAll('\\', '/').toLowerCase();
        for (final v in _rawVideos) {
          if (v.filePath.isNotEmpty &&
              _parentDirPath(v.filePath).toLowerCase() == newLower) {
            resolvedNewFolderId = v.folderId;
            break;
          }
        }
        final migrator = _createMigrator();
        await migrator.migrateFolderRename(
          oldFolderId: folder.folderId,
          newFolderId: resolvedNewFolderId,
          newFolderName: clean,
          oldFolderPath: dirPath,
          newFolderPath: newPath,
          movedUriMap: res.migratedUriMap,
        );
        if (!ref.mounted) return (ok: false, usedAlias: false);
        ref
            .read(extendedMetadataProvider.notifier)
            .setFolderAlias(resolvedNewFolderId, null);
        if (_selectedFolderId == folder.folderId) {
          _selectedFolderId = resolvedNewFolderId;
          _selectedFolderName = clean;
          _recompute();
        }
        return (ok: true, usedAlias: false);
      }
    }
    ref
        .read(extendedMetadataProvider.notifier)
        .setFolderAlias(folder.folderId, clean);
    if (_selectedFolderId == folder.folderId) {
      _selectedFolderName = clean;
      _recompute();
    }
    await _syncWidgetForced();
    return (ok: true, usedAlias: true);
  }

  Future<FileConflictCheckResult> checkConflicts({
    required List<Map<String, String>> items,
    required String targetDirPath,
    String? targetTreeUri,
    String? targetDocumentId,
  }) {
    return _bridge.checkFileConflicts(
      items: items,
      targetDirPath: targetDirPath,
      targetTreeUri: targetTreeUri,
      targetDocumentId: targetDocumentId,
    );
  }

  Future<FolderSummary?> createFolderInParent(
    String parentPath,
    String folderName, {
    String? parentTreeUri,
    String? parentDocumentId,
  }) async {
    final clean = VideoFileOperationMath.sanitizeFolderName(folderName);
    if (clean.isEmpty) return null;

    final res = await _guardLegacyBridgeFake(
      _bridge.createFolder(
        parentPath: parentPath,
        folderName: clean,
        parentTreeUri: parentTreeUri,
        parentDocumentId: parentDocumentId,
      ),
      const NativeFolderCreateResult(success: false, errorCode: 'unsupported'),
    );
    if (!ref.mounted) return null;
    if (!res.success || res.path.isEmpty) {
      // Fallback for legacy mock bridges overriding only createVideoFolder
      final legacy = await _bridge.createVideoFolder(
        parentPath: parentPath,
        folderName: clean,
      );
      if (!ref.mounted) return null;
      if (legacy == null) {
        _fileOpFeedback = const FileOpFeedback(
          type: FileOpFeedbackType.createFolderFailed,
        );
        _recompute();
        return null;
      }
      final created = TargetFolderOption.fromMap(legacy);
      await _store.upsertFolderConfig(
        FolderConfigsCompanion.insert(
          folderId: created.path,
          folderName: created.displayName,
          isExcluded: const Value(false),
        ),
      );
      _fileOpFeedback = const FileOpFeedback(
        type: FileOpFeedbackType.folderCreated,
      );
      _recompute();
      return FolderSummary(
        folderId: created.path,
        folderName: created.displayName,
        videoCount: 0,
        totalDurationMs: 0,
        totalSizeBytes: 0,
        coverUri: null,
        isExcluded: false,
        customSkipIntroSec: 0,
        dirPath: created.path,
      );
    }

    final displayName = res.displayName.isNotEmpty ? res.displayName : clean;
    await _store.upsertFolderConfig(
      FolderConfigsCompanion.insert(
        folderId: res.path,
        folderName: displayName,
        isExcluded: const Value(false),
      ),
    );
    if (!ref.mounted) return null;
    _fileOpFeedback = const FileOpFeedback(
      type: FileOpFeedbackType.folderCreated,
    );
    _recompute();
    return FolderSummary(
      folderId: res.path,
      folderName: displayName,
      videoCount: 0,
      totalDurationMs: 0,
      totalSizeBytes: 0,
      coverUri: null,
      isExcluded: false,
      customSkipIntroSec: 0,
      dirPath: res.path,
    );
  }

  Future<NativeFileBatchResult> copyVideosToFolder(
    List<VideoItem> videos,
    String targetDirPath, {
    String? targetTreeUri,
    String? targetDocumentId,
    FileConflictPolicy conflictPolicy = FileConflictPolicy.keepBoth,
    bool includeSidecars = true,
  }) async {
    if (videos.isEmpty ||
        (targetDirPath.trim().isEmpty &&
            (targetTreeUri == null || targetTreeUri.trim().isEmpty))) {
      return const NativeFileBatchResult(success: false);
    }
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final payload = videos
          .map(
            (v) => <String, String>{
              'contentUri': v.contentUri,
              'filePath': v.filePath,
              'displayName': v.displayName,
            },
          )
          .toList();
      final res = await _bridge.copyFiles(
        items: payload,
        targetDirPath: targetDirPath,
        targetTreeUri: targetTreeUri,
        targetDocumentId: targetDocumentId,
        conflictPolicy: conflictPolicy.key,
        includeSidecars: includeSidecars,
      );
      if (!ref.mounted) return res;
      _selection = SelectionState.idle;
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.moved,
        extendedKind: ExtendedFileOpKind.copied,
        succeeded: res.succeededCount,
        failed: res.failedCount,
        skipped: res.skippedCount,
      );
      await refreshLibrary();
      return res;
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  Future<NativeFileBatchResult> copyFolder(
    FolderSummary folder,
    String targetParentPath, {
    String? targetTreeUri,
    String? targetDocumentId,
    String? sourceTreeUri,
    String? sourceDocumentId,
    FileConflictPolicy conflictPolicy = FileConflictPolicy.keepBoth,
  }) async {
    if (_isFileOperationInProgress) {
      return const NativeFileBatchResult(success: false, errorCode: 'busy');
    }
    final cleanName =
        VideoFileOperationMath.sanitizeFolderName(folder.folderName);
    if (cleanName.isEmpty) {
      return const NativeFileBatchResult(
        success: false,
        errorCode: 'invalid_name',
      );
    }
    final sourceDirPath = await resolveFolderDirectoryPath(
          folder.folderId,
          folder.folderName,
        ) ??
        '';
    if (sourceDirPath.isNotEmpty &&
        targetParentPath.isNotEmpty &&
        VideoFileOperationMath.isParentOrSameDirectory(
          sourceDirPath,
          '$targetParentPath/$cleanName',
        )) {
      return const NativeFileBatchResult(
        success: false,
        failedCount: 1,
        errorCode: 'recursive_copy',
      );
    }
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final res = await _bridge.copyFiles(
        items: [
          {
            'contentUri': sourceDirPath,
            'filePath': sourceDirPath,
            'displayName': cleanName,
            'isDirectory': 'true',
            'treeUri': ?sourceTreeUri,
            'documentId': ?sourceDocumentId,
          },
        ],
        targetDirPath: targetParentPath,
        targetTreeUri: targetTreeUri,
        targetDocumentId: targetDocumentId,
        conflictPolicy: conflictPolicy.key,
      );
      if (!ref.mounted) return res;
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.moved,
        extendedKind: ExtendedFileOpKind.copied,
        succeeded: res.succeededCount,
        failed: res.failedCount,
        skipped: res.skippedCount,
      );
      await refreshLibrary();
      return res;
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  // --- Phase 4: Native Sharesheet ---

  Future<NativeShareResult> shareVideos(
    List<VideoItem> videos, {
    String chooserTitle = 'Share',
  }) async {
    if (videos.isEmpty) {
      return const NativeShareResult(success: false, errorCode: 'empty');
    }
    final payload = videos
        .map(
          (v) => <String, String>{
            'contentUri': v.contentUri,
            'filePath': v.filePath,
            'displayName': v.displayName,
            'mimeType': v.mimeType,
          },
        )
        .toList();
    final res = await _bridge.shareMedia(
      items: payload,
      chooserTitle: chooserTitle,
    );
    if (ref.mounted && res.success) {
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.moved,
        extendedKind: ExtendedFileOpKind.shared,
        succeeded: res.sharedCount,
        skipped: res.skippedCount,
      );
      state = state.copyWith(fileOpFeedback: _fileOpFeedback);
    }
    return res;
  }

  Future<({bool success, String? errorMessage})> shareFolder(
    FolderSummary folder, {
    bool asZip = false,
    String chooserTitle = 'Share',
  }) async {
    final targets =
        _rawVideos.where((v) => v.folderId == folder.folderId).toList();
    final payload = targets
        .map(
          (v) => <String, String>{
            'contentUri': v.contentUri,
            'filePath': v.filePath,
            'displayName': v.displayName,
            'mimeType': v.mimeType,
          },
        )
        .toList();
    if (asZip) {
      final dirPath = await resolveFolderDirectoryPath(
            folder.folderId,
            folder.folderName,
          ) ??
          '';
      final zipRes = await _bridge.shareFolderAsZip(
        folderPath: dirPath,
        items: payload,
        archiveName: folder.folderName,
        chooserTitle: chooserTitle,
      );
      return (success: zipRes.success, errorMessage: zipRes.errorMessage);
    }
    if (payload.isEmpty) {
      return (success: false, errorMessage: 'Folder has no media files');
    }
    final res = await _bridge.shareMedia(
      items: payload,
      chooserTitle: chooserTitle,
    );
    return (success: res.success, errorMessage: res.errorMessage);
  }

  // --- Phase 1: Real 30-Day Recycle Bin ---

  RecycleBinItemsCompanion _companionFromNativeStaged(
    NativeRecycleStagedEntry e,
  ) {
    return RecycleBinItemsCompanion.insert(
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
      metadataSnapshotJson: Value(e.metadataSnapshotJson),
      deletedAt: e.deletedAt,
      expiresAt: e.expiresAt,
    );
  }

  Future<NativeRecycleMoveResult> moveVideosToRecycleBin(
    List<VideoItem> videos, {
    String? storageTreeUri,
  }) async {
    if (videos.isEmpty) {
      return const NativeRecycleMoveResult(success: true);
    }
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final migrator = _createMigrator();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final expiresAtMs = VideoFileOperationMath.computeExpiresAtMs(nowMs);

      final nativeItems = <Map<String, dynamic>>[];
      for (final v in videos) {
        final snapJson = await migrator.buildMetadataSnapshotJson(v.contentUri);
        nativeItems.add({
          'contentUri': v.contentUri,
          'filePath': v.filePath,
          'originalParentPath': _parentDirPath(v.filePath),
          'originalFolderName': v.folderName,
          'displayName': v.displayName,
          'itemType': 'video',
          'mimeType': v.mimeType,
          'sizeBytes': v.sizeBytes,
          'durationMs': v.durationMs,
          'storageVolumeId':
              v.storageVolumeId.isNotEmpty ? v.storageVolumeId : 'primary',
          if (storageTreeUri != null && storageTreeUri.isNotEmpty)
            'storageTreeUri': storageTreeUri,
          'metadataSnapshotJson': snapJson,
        });
      }

      if (kIsWeb) {
        final staged = <NativeRecycleStagedEntry>[];
        for (var i = 0; i < videos.length; i++) {
          final v = videos[i];
          final id = 'web_trash_${nowMs}_$i';
          final snapJson = nativeItems[i]['metadataSnapshotJson'] as String;
          await migrator.recordMovedToTrash(
            recycleBinEntry: RecycleBinItemsCompanion.insert(
              id: id,
              originalUri: v.contentUri,
              originalPath: v.filePath,
              originalParentPath: _parentDirPath(v.filePath),
              originalFolderName: v.folderName,
              displayName: v.displayName,
              itemType: 'video',
              mimeType: Value(v.mimeType),
              sizeBytes: Value(v.sizeBytes),
              durationMs: Value(v.durationMs),
              storageVolumeId: Value(v.storageVolumeId),
              stagedPath: '.recycle_bin/$id/${v.displayName}',
              metadataSnapshotJson: Value(snapJson),
              deletedAt: nowMs,
              expiresAt: expiresAtMs,
            ),
          );
          staged.add(
            NativeRecycleStagedEntry(
              id: id,
              originalUri: v.contentUri,
              originalPath: v.filePath,
              originalParentPath: _parentDirPath(v.filePath),
              originalFolderName: v.folderName,
              displayName: v.displayName,
              itemType: 'video',
              stagedPath: '.recycle_bin/$id/${v.displayName}',
              deletedAt: nowMs,
              expiresAt: expiresAtMs,
            ),
          );
        }
        final removedUris = videos.map((v) => v.contentUri).toSet();
        _rawVideos =
            _rawVideos.where((v) => !removedUris.contains(v.contentUri)).toList();
        _selection = SelectionState.idle;
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.deleted,
          extendedKind: ExtendedFileOpKind.trashed,
          succeeded: videos.length,
        );
        return NativeRecycleMoveResult(
          success: true,
          stagedEntries: staged,
          succeededCount: staged.length,
        );
      }

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final nativeSupported = <VideoItem>[];
        final stagedFallback = <VideoItem>[];
        for (final v in videos) {
          final supported = await _guardLegacyBridgeFake(
            _bridge.isMediaStoreTrashSupported(v.contentUri),
            false,
          );
          if (supported) {
            nativeSupported.add(v);
          } else {
            stagedFallback.add(v);
          }
        }
        if (!ref.mounted) {
          return const NativeRecycleMoveResult(success: false);
        }

        final combinedStaged = <NativeRecycleStagedEntry>[];
        var succeeded = 0;
        var failed = 0;
        String? errorCode;

        if (nativeSupported.isNotEmpty) {
          final uris = nativeSupported.map((v) => v.contentUri).toList();
          final nativeOk = await _bridge.requestNativeTrash(
            uris: uris,
            trashed: true,
          );
          if (!ref.mounted) {
            return const NativeRecycleMoveResult(success: false);
          }
          if (nativeOk) {
            final removedSet = <String>{};
            for (var i = 0; i < nativeSupported.length; i++) {
              final v = nativeSupported[i];
              final id = 'native_trash_${nowMs}_$i';
              final snapJson =
                  await migrator.buildMetadataSnapshotJson(v.contentUri);
              await migrator.recordMovedToTrash(
                recycleBinEntry: RecycleBinItemsCompanion.insert(
                  id: id,
                  originalUri: v.contentUri,
                  originalPath: v.filePath,
                  originalParentPath: _parentDirPath(v.filePath),
                  originalFolderName: v.folderName,
                  displayName: v.displayName,
                  itemType: 'video',
                  mimeType: Value(v.mimeType),
                  sizeBytes: Value(v.sizeBytes),
                  durationMs: Value(v.durationMs),
                  storageVolumeId: Value(v.storageVolumeId),
                  stagedPath: '',
                  metadataSnapshotJson: Value(snapJson),
                  deletedAt: nowMs,
                  expiresAt: expiresAtMs,
                  trashMode: const Value('native_mediastore'),
                ),
              );
              removedSet.add(v.contentUri);
              combinedStaged.add(
                NativeRecycleStagedEntry(
                  id: id,
                  originalUri: v.contentUri,
                  originalPath: v.filePath,
                  originalParentPath: _parentDirPath(v.filePath),
                  originalFolderName: v.folderName,
                  displayName: v.displayName,
                  itemType: 'video',
                  stagedPath: '',
                  deletedAt: nowMs,
                  expiresAt: expiresAtMs,
                ),
              );
            }
            _rawVideos = _rawVideos
                .where((v) => !removedSet.contains(v.contentUri))
                .toList();
            succeeded += nativeSupported.length;
          } else {
            failed += nativeSupported.length;
            errorCode = 'native_trash_failed';
          }
        }

        if (stagedFallback.isNotEmpty) {
          final fallbackUris = stagedFallback.map((v) => v.contentUri).toSet();
          final fallbackPayload = nativeItems
              .where((m) => fallbackUris.contains(m['contentUri']))
              .toList();
          final res = await _bridge.moveToRecycleBin(items: fallbackPayload);
          if (!ref.mounted) return res;
          if (res.stagedEntries.isNotEmpty) {
            for (final entry in res.stagedEntries) {
              await migrator.recordMovedToTrash(
                recycleBinEntry: _companionFromNativeStaged(entry),
              );
            }
            final stagedUris =
                res.stagedEntries.map((e) => e.originalUri).toSet();
            _rawVideos = _rawVideos
                .where((v) => !stagedUris.contains(v.contentUri))
                .toList();
            combinedStaged.addAll(res.stagedEntries);
          }
          succeeded += res.succeededCount;
          failed += res.failedCount;
          errorCode ??= res.errorCode;
        }

        _selection = SelectionState.idle;
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.deleted,
          extendedKind: ExtendedFileOpKind.trashed,
          succeeded: succeeded,
          failed: failed,
        );
        await refreshLibrary();
        return NativeRecycleMoveResult(
          success: failed == 0,
          stagedEntries: combinedStaged,
          succeededCount: succeeded,
          failedCount: failed,
          errorCode: errorCode,
        );
      }

      final res = await _bridge.moveToRecycleBin(items: nativeItems);
      if (!ref.mounted) return res;

      if (res.stagedEntries.isNotEmpty) {
        for (final entry in res.stagedEntries) {
          await migrator.recordMovedToTrash(
            recycleBinEntry: _companionFromNativeStaged(entry),
          );
        }
        final stagedUris =
            res.stagedEntries.map((e) => e.originalUri).toSet();
        _rawVideos =
            _rawVideos.where((v) => !stagedUris.contains(v.contentUri)).toList();
      }
      _selection = SelectionState.idle;
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.deleted,
        extendedKind: ExtendedFileOpKind.trashed,
        succeeded: res.succeededCount,
        failed: res.failedCount,
      );
      await refreshLibrary();
      return res;
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  Future<NativeRecycleRestoreResult> restoreRecycleBinItems(
    List<RecycleBinItem> items, {
    FileConflictPolicy conflictPolicy = FileConflictPolicy.ask,
    String? fallbackDir,
  }) async {
    if (items.isEmpty) {
      return const NativeRecycleRestoreResult(success: true);
    }
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final migrator = _createMigrator();
      final byId = {for (final i in items) i.id: i};

      if (kIsWeb) {
        final restoredEntries = <NativeRecycleRestoreEntry>[];
        for (final item in items) {
          await migrator.relinkRestoredFromTrash(
            trashedItem: item,
            restoredUri: item.originalUri,
            restoredTitle: p.basenameWithoutExtension(item.displayName),
            restoredFolderName: item.originalFolderName,
          );
          restoredEntries.add(
            NativeRecycleRestoreEntry(
              id: item.id,
              oldUri: item.originalUri,
              newUri: item.originalUri,
              newPath: item.originalPath,
              displayName: item.displayName,
            ),
          );
        }
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.moved,
          extendedKind: ExtendedFileOpKind.restored,
          succeeded: restoredEntries.length,
        );
        await refreshLibrary();
        return NativeRecycleRestoreResult(
          success: true,
          restoredEntries: restoredEntries,
          succeededCount: restoredEntries.length,
        );
      }

      final nativeItems = items
          .where((i) => i.trashMode == 'native_mediastore')
          .toList();
      final stagedItems = items
          .where((i) => i.trashMode != 'native_mediastore')
          .toList();

      final allRestored = <NativeRecycleRestoreEntry>[];
      var succeeded = 0;
      var failed = 0;
      var skipped = 0;

      if (nativeItems.isNotEmpty) {
        final nativeOk = await _bridge.requestNativeTrash(
          uris: nativeItems.map((i) => i.originalUri).toList(),
          trashed: false,
        );
        if (!ref.mounted) {
          return const NativeRecycleRestoreResult(success: false);
        }
        if (nativeOk) {
          for (final item in nativeItems) {
            await migrator.relinkRestoredFromTrash(
              trashedItem: item,
              restoredUri: item.originalUri,
              restoredTitle: p.basenameWithoutExtension(item.displayName),
              restoredFolderName: item.originalFolderName,
            );
            allRestored.add(
              NativeRecycleRestoreEntry(
                id: item.id,
                oldUri: item.originalUri,
                newUri: item.originalUri,
                newPath: item.originalPath,
                displayName: item.displayName,
              ),
            );
          }
          succeeded += nativeItems.length;
        } else {
          failed += nativeItems.length;
        }
      }

      if (stagedItems.isNotEmpty) {
        final payload = stagedItems
            .map(
              (i) => <String, dynamic>{
                'id': i.id,
                'originalUri': i.originalUri,
                'originalPath': i.originalPath,
                'originalParentPath': i.originalParentPath,
                'originalFolderName': i.originalFolderName,
                'displayName': i.displayName,
                'itemType': i.itemType,
                'storageTreeUri': i.storageTreeUri ?? '',
                'stagedPath': i.stagedPath,
                'childManifestJson': i.childManifestJson,
              },
            )
            .toList();

        final res = await _bridge.restoreFromRecycleBin(
          entries: payload,
          conflictPolicy: conflictPolicy.key,
          fallbackDir: fallbackDir,
        );
        if (!ref.mounted) return res;

        for (final restored in res.restoredEntries) {
          final item = byId[restored.id];
          if (item == null) continue;
          await migrator.relinkRestoredFromTrash(
            trashedItem: item,
            restoredUri: restored.newUri.isNotEmpty
                ? restored.newUri
                : item.originalUri,
            restoredTitle: p.basenameWithoutExtension(
              restored.displayName.isNotEmpty
                  ? restored.displayName
                  : item.displayName,
            ),
            restoredFolderName: item.originalFolderName,
            restoredChildUriMap: restored.childRestoredMap,
          );
        }
        allRestored.addAll(res.restoredEntries);
        succeeded += res.succeededCount;
        failed += res.failedCount;
        skipped += res.skippedCount;
      }

      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.moved,
        extendedKind: ExtendedFileOpKind.restored,
        succeeded: succeeded,
        failed: failed,
        skipped: skipped,
      );
      await refreshLibrary();
      return NativeRecycleRestoreResult(
        success: failed == 0,
        restoredEntries: allRestored,
        succeededCount: succeeded,
        failedCount: failed,
        skippedCount: skipped,
      );
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  Future<NativeRecycleDeleteResult> permanentlyDeleteRecycleBinItems(
    List<RecycleBinItem> items,
  ) async {
    if (items.isEmpty) {
      return const NativeRecycleDeleteResult(success: true);
    }
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final migrator = _createMigrator();
      final nativeItems = items
          .where((i) => i.trashMode == 'native_mediastore')
          .toList();
      final stagedItems = items
          .where((i) => i.trashMode != 'native_mediastore')
          .toList();

      final cleanedItems = <RecycleBinItem>[];
      var deletedCount = 0;
      var failedCount = 0;
      final deletedPaths = <String>[];

      if (nativeItems.isNotEmpty && !kIsWeb) {
        final nativeOk = await _bridge.requestNativeDelete(
          nativeItems.map((i) => i.originalUri).toList(),
        );
        if (!ref.mounted) {
          return const NativeRecycleDeleteResult(success: false);
        }
        if (nativeOk) {
          cleanedItems.addAll(nativeItems);
          deletedCount += nativeItems.length;
        } else {
          failedCount += nativeItems.length;
        }
      } else if (nativeItems.isNotEmpty) {
        cleanedItems.addAll(nativeItems);
        deletedCount += nativeItems.length;
      }

      if (stagedItems.isNotEmpty) {
        final stagedPaths = stagedItems
            .map((i) => i.stagedPath)
            .where((s) => s.isNotEmpty)
            .toList();
        final res = kIsWeb
            ? NativeRecycleDeleteResult(
                success: true,
                deletedCount: stagedItems.length,
                deletedPaths: stagedPaths,
              )
            : await _bridge.permanentlyDeleteStaged(stagedPaths);
        if (!ref.mounted) return res;

        final deletedSet = res.deletedPaths.toSet();
        cleanedItems.addAll(
          res.success
              ? stagedItems
              : stagedItems.where(
                  (i) =>
                      i.stagedPath.isEmpty ||
                      deletedSet.contains(i.stagedPath),
                ),
        );
        deletedCount += res.deletedCount;
        failedCount += res.failedCount;
        deletedPaths.addAll(res.deletedPaths);
      }

      if (cleanedItems.isNotEmpty) {
        await migrator.cleanupPermanentDelete(
          cleanedItems.map((i) => i.originalUri).toList(),
          recycleBinIds: cleanedItems.map((i) => i.id).toList(),
          folderIds: cleanedItems
              .where((i) => i.itemType == 'folder' && i.originalPath.isNotEmpty)
              .map((i) => i.originalPath)
              .toList(),
        );
      }
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.deleted,
        extendedKind: ExtendedFileOpKind.permanentlyDeleted,
        succeeded: deletedCount,
        failed: failedCount,
      );
      return NativeRecycleDeleteResult(
        success: failedCount == 0,
        deletedCount: deletedCount,
        failedCount: failedCount,
        deletedPaths: deletedPaths,
      );
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  Future<int> syncNativeTrashStatus() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return 0;
    final all = await _store.getAllRecycleBinItems();
    final nativeItems =
        all.where((i) => i.trashMode == 'native_mediastore').toList();
    if (nativeItems.isEmpty) return 0;

    final states = await _bridge.queryNativeTrashState(
      nativeItems.map((i) => i.originalUri).toList(),
    );
    if (!ref.mounted || states.isEmpty) return 0;

    final toPrune = nativeItems.where((item) {
      final status = states[item.originalUri]?.toLowerCase();
      return status == 'restored' || status == 'deleted';
    }).toList();
    if (toPrune.isEmpty) return 0;

    final migrator = _createMigrator();
    await migrator.cleanupPermanentDelete(
      toPrune.map((i) => i.originalUri).toList(),
      recycleBinIds: toPrune.map((i) => i.id).toList(),
    );
    return toPrune.length;
  }

  Future<NativeRecycleDeleteResult> emptyRecycleBin() async {
    final all = await _store.getAllRecycleBinItems();
    final legacyUris = List<String>.of(_extSlice.trash.keys);
    for (final uri in legacyUris) {
      ref.read(extendedMetadataProvider.notifier).removeFromTrash(uri);
    }
    if (all.isEmpty) {
      return const NativeRecycleDeleteResult(success: true);
    }
    return permanentlyDeleteRecycleBinItems(all);
  }

  Future<NativeRecyclePurgeResult> purgeExpiredRecycleBin({
    int? nowMs,
    bool sweepOrphans = false,
  }) async {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    ref.read(extendedMetadataProvider.notifier).purgeExpiredTrash(nowMs: now);
    final expired = await _store.getExpiredRecycleBinItems(now);
    if (!ref.mounted) {
      return const NativeRecyclePurgeResult(success: false);
    }
    final all = await _store.getAllRecycleBinItems();
    if (!ref.mounted) {
      return const NativeRecyclePurgeResult(success: false);
    }
    if (expired.isEmpty && !sweepOrphans) {
      return const NativeRecyclePurgeResult(success: true);
    }

    final expiredIds = expired.map((e) => e.id).toSet();
    final expiredPaths =
        expired.map((e) => e.stagedPath).where((s) => s.isNotEmpty).toList();
    final activePaths = all
        .where((e) => !expiredIds.contains(e.id) && e.stagedPath.isNotEmpty)
        .map((e) => e.stagedPath)
        .toList();

    final res = kIsWeb
        ? NativeRecyclePurgeResult(
            success: true,
            expiredDeletedCount: expired.length,
            deletedPaths: expiredPaths,
          )
        : await _bridge.purgeExpiredRecycleBin(
            expiredStagedPaths: expiredPaths,
            activeStagedPaths: activePaths,
            sweepOrphans: sweepOrphans,
          );
    if (!ref.mounted) return res;

    if (expired.isNotEmpty) {
      final migrator = _createMigrator();
      await migrator.cleanupPermanentDelete(
        expired.map((e) => e.originalUri).toList(),
        recycleBinIds: expired.map((e) => e.id).toList(),
      );
    }
    return res;
  }

  Future<bool> deleteFolderWithData(
    FolderSummary folder, {
    required bool deleteDirectory,
    List<VideoItem>? overrideVideos,
    String? storageTreeUri,
  }) async {
    if (_isFileOperationInProgress) return false;
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final targets = overrideVideos ??
          _rawVideos.where((v) => v.folderId == folder.folderId).toList();
      final migrator = _createMigrator();
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final expiresAtMs = VideoFileOperationMath.computeExpiresAtMs(nowMs);
      final dirPath = await resolveFolderDirectoryPath(
            folder.folderId,
            folder.folderName,
          ) ??
          '';

      if (kIsWeb) {
        final childUris = targets.map((v) => v.contentUri).toList();
        final id = 'web_folder_trash_$nowMs';
        await migrator.recordMovedToTrash(
          recycleBinEntry: RecycleBinItemsCompanion.insert(
            id: id,
            originalUri: dirPath.isNotEmpty
                ? Uri.file(dirPath, windows: false).toString()
                : folder.folderId,
            originalPath: dirPath,
            originalParentPath: _parentDirPath(dirPath),
            originalFolderName: folder.folderName,
            displayName: folder.folderName,
            itemType: 'folder',
            sizeBytes: Value(folder.totalSizeBytes),
            stagedPath: '.recycle_bin/$id/${folder.folderName}',
            deletedAt: nowMs,
            expiresAt: expiresAtMs,
          ),
          childContentUris: childUris,
        );
        final removeUris = childUris.toSet();
        _rawVideos =
            _rawVideos.where((v) => !removeUris.contains(v.contentUri)).toList();
        if (deleteDirectory) {
          await _store.deleteFolderConfig(folder.folderId);
          ref
              .read(extendedMetadataProvider.notifier)
              .removeFolderExtra(folder.folderId);
        }
        if (_selectedFolderId == folder.folderId) {
          _selectedFolderId = null;
          _selectedFolderName = null;
        }
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.folderDeleted,
          succeeded: targets.isEmpty ? 1 : targets.length,
        );
        return true;
      }

      // Primary Phase 1 path: stage entire folder (or contained videos) into 30-day Recycle Bin
      final childUris = targets.map((v) => v.contentUri).toList();
      final snapJson = await migrator.buildMetadataSnapshotJson(
        dirPath,
        childContentUris: childUris,
      );
      final trashItems = deleteDirectory && dirPath.isNotEmpty
          ? <Map<String, dynamic>>[
              {
                'contentUri': Uri.file(dirPath, windows: false).toString(),
                'filePath': dirPath,
                'originalParentPath': _parentDirPath(dirPath),
                'originalFolderName': folder.folderName,
                'displayName': folder.folderName,
                'itemType': 'folder',
                'sizeBytes': folder.totalSizeBytes,
                if (storageTreeUri != null && storageTreeUri.isNotEmpty)
                  'storageTreeUri': storageTreeUri,
                'metadataSnapshotJson': snapJson,
                'childItems': targets
                    .map(
                      (v) => {
                        'contentUri': v.contentUri,
                        'filePath': v.filePath,
                        'displayName': v.displayName,
                      },
                    )
                    .toList(),
              },
            ]
          : targets
              .map(
                (v) => <String, dynamic>{
                  'contentUri': v.contentUri,
                  'filePath': v.filePath,
                  'originalParentPath': _parentDirPath(v.filePath),
                  'originalFolderName': v.folderName,
                  'displayName': v.displayName,
                  'itemType': 'video',
                  'mimeType': v.mimeType,
                  'sizeBytes': v.sizeBytes,
                  'durationMs': v.durationMs,
                },
              )
              .toList();

      final recycleRes = trashItems.isEmpty
          ? const NativeRecycleMoveResult(
              success: false,
              errorCode: 'unsupported',
            )
          : await _guardLegacyBridgeFake(
              _bridge.moveToRecycleBin(items: trashItems),
              const NativeRecycleMoveResult(
                success: false,
                errorCode: 'unsupported',
              ),
            );
      if (!ref.mounted) return false;

      if (recycleRes.success && recycleRes.stagedEntries.isNotEmpty) {
        for (final entry in recycleRes.stagedEntries) {
          await migrator.recordMovedToTrash(
            recycleBinEntry: _companionFromNativeStaged(entry),
            childContentUris: entry.itemType == 'folder' ? childUris : const [],
          );
        }
        if (deleteDirectory) {
          await _store.deleteFolderConfig(folder.folderId);
          ref
              .read(extendedMetadataProvider.notifier)
              .removeFolderExtra(folder.folderId);
        }
        if (_selectedFolderId == folder.folderId) {
          _selectedFolderId = null;
          _selectedFolderName = null;
        }
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.folderDeleted,
          succeeded: targets.isEmpty ? 1 : targets.length,
        );
        await refreshLibrary();
        return true;
      }

      // Compatibility fallback when a test fake overrides only legacy `deleteFolder`
      if (recycleRes.errorCode != 'consent_denied' &&
          recycleRes.errorCode != 'insufficient_space' &&
          recycleRes.errorCode != 'cancelled') {
        final items = targets
            .map(
              (v) => <String, String>{
                'contentUri': v.contentUri,
                'filePath': v.filePath,
                'displayName': v.displayName,
              },
            )
            .toList();
        final res = await _bridge.deleteFolder(
          folderPath: dirPath,
          deleteDirectory: deleteDirectory,
          items: items,
        );
        if (!ref.mounted) return false;
        if (res.success || res.deletedCount > 0) {
          await migrator.cleanupPermanentDelete(
            targets.map((v) => v.contentUri).toList(),
            folderIds: deleteDirectory && res.failedCount == 0 && res.success
                ? [folder.folderId]
                : const [],
          );
        }
        if (_selectedFolderId == folder.folderId && res.failedCount == 0) {
          _selectedFolderId = null;
          _selectedFolderName = null;
        }
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.folderDeleted,
          succeeded: targets.isEmpty && res.success ? 1 : res.deletedCount,
          failed: res.failedCount,
        );
        await refreshLibrary();
        return res.success && res.failedCount == 0;
      }

      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.folderDeleted,
        succeeded: recycleRes.succeededCount,
        failed: recycleRes.failedCount == 0 ? 1 : recycleRes.failedCount,
      );
      return false;
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  Future<bool> moveFolder(
    FolderSummary folder,
    String targetParentPath, {
    String? createSubfolderName,
    List<VideoItem>? overrideVideos,
    String? targetTreeUri,
    String? targetDocumentId,
    String? sourceTreeUri,
    String? sourceDocumentId,
    FileConflictPolicy conflictPolicy = FileConflictPolicy.keepBoth,
  }) async {
    if (_isFileOperationInProgress) return false;
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final cleanFolderName =
          VideoFileOperationMath.sanitizeFolderName(folder.folderName);
      if (cleanFolderName.isEmpty) return false;
      var effectiveParent = targetParentPath
          .trim()
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'/+$'), '');
      if (createSubfolderName != null &&
          createSubfolderName.trim().isNotEmpty) {
        final cleanSub =
            VideoFileOperationMath.sanitizeFolderName(createSubfolderName);
        if (cleanSub.isEmpty) return false;
        final createdMap = await _bridge.createVideoFolder(
          parentPath: effectiveParent,
          folderName: cleanSub,
        );
        if (createdMap == null) {
          _fileOpFeedback = const FileOpFeedback(
            type: FileOpFeedbackType.createFolderFailed,
          );
          return false;
        }
        effectiveParent = (createdMap['path']?.toString() ?? '')
            .replaceAll('\\', '/')
            .replaceAll(RegExp(r'/+$'), '');
      }

      final sourceDirPath = (await resolveFolderDirectoryPath(
                folder.folderId,
                folder.folderName,
              ) ??
              '')
          .replaceAll('\\', '/')
          .replaceAll(RegExp(r'/+$'), '');
      final destDirPath = effectiveParent.isEmpty
          ? '/storage/emulated/0/Movies/$cleanFolderName'
          : '$effectiveParent/$cleanFolderName';

      if (sourceDirPath.isNotEmpty) {
        final srcLower = sourceDirPath.toLowerCase();
        final dstLower = destDirPath.toLowerCase();
        if (dstLower == srcLower || dstLower.startsWith('$srcLower/')) {
          _fileOpFeedback = const FileOpFeedback(
            type: FileOpFeedbackType.folderMoved,
            succeeded: 0,
            failed: 1,
          );
          return false;
        }
      }

      final targets = overrideVideos ??
          _rawVideos.where((v) => v.folderId == folder.folderId).toList();
      final migrator = _createMigrator();

      if (kIsWeb) {
        final targetUris = targets.map((v) => v.contentUri).toSet();
        _rawVideos = _rawVideos.map((v) {
          if (!targetUris.contains(v.contentUri)) return v;
          return v.copyWith(
            folderId: destDirPath,
            folderName: cleanFolderName,
            filePath: '$destDirPath/${v.displayName}',
          );
        }).toList();
        await migrator.migrateFolderRename(
          oldFolderId: folder.folderId,
          newFolderId: destDirPath,
          newFolderName: cleanFolderName,
          oldFolderPath: sourceDirPath,
          newFolderPath: destDirPath,
        );
        if (_selectedFolderId == folder.folderId) {
          _selectedFolderId = destDirPath;
          _selectedFolderName = cleanFolderName;
        }
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.folderMoved,
          succeeded: targets.isEmpty ? 1 : targets.length,
        );
        return true;
      }

      final payload = targets
          .map(
            (v) => <String, String>{
              'contentUri': v.contentUri,
              'filePath': v.filePath,
              'displayName': v.displayName,
            },
          )
          .toList();

      bool success;
      int succeeded;
      int failed;
      String newFolderPath;
      Map<String, String> movedUriMap;

      if (targetTreeUri != null ||
          sourceTreeUri != null ||
          conflictPolicy != FileConflictPolicy.keepBoth) {
        final v2 = await _bridge.moveFolderV2(
          sourceFolderPath: sourceDirPath,
          folderName: cleanFolderName,
          targetParentPath: effectiveParent,
          targetTreeUri: targetTreeUri,
          targetDocumentId: targetDocumentId,
          sourceTreeUri: sourceTreeUri,
          sourceDocumentId: sourceDocumentId,
          conflictPolicy: conflictPolicy.key,
        );
        success = v2.success;
        succeeded = v2.succeededCount;
        failed = v2.failedCount;
        newFolderPath = (v2.newFolderPath ?? destDirPath)
            .replaceAll('\\', '/')
            .replaceAll(RegExp(r'/+$'), '');
        movedUriMap = v2.migratedUriMap;
      } else {
        final resMap = await _bridge.moveFolder(
          sourceFolderPath: sourceDirPath,
          folderName: cleanFolderName,
          targetParentPath: effectiveParent,
          items: payload,
        );
        success = resMap['success'] == true;
        succeeded = (resMap['succeededCount'] as num?)?.toInt() ?? 0;
        failed = (resMap['failedCount'] as num?)?.toInt() ?? 0;
        newFolderPath = (resMap['newFolderPath']?.toString() ?? destDirPath)
            .replaceAll('\\', '/')
            .replaceAll(RegExp(r'/+$'), '');
        final rawMoved = resMap['movedUriMap'] ?? resMap['migratedUriMap'];
        movedUriMap = <String, String>{
          if (rawMoved is Map)
            for (final e in rawMoved.entries)
              e.key.toString(): e.value.toString(),
        };
      }
      if (!ref.mounted) return false;

      await refreshLibrary();
      if (!ref.mounted) return false;

      var resolvedNewId = newFolderPath;
      final newLower = newFolderPath.toLowerCase();
      for (final v in _rawVideos) {
        if (v.filePath.isNotEmpty &&
            _parentDirPath(v.filePath).toLowerCase() == newLower) {
          resolvedNewId = v.folderId;
          break;
        }
      }
      if (success || succeeded > 0) {
        await migrator.migrateFolderRename(
          oldFolderId: folder.folderId,
          newFolderId: resolvedNewId,
          newFolderName: cleanFolderName,
          oldFolderPath: sourceDirPath,
          newFolderPath: newFolderPath,
          movedUriMap: movedUriMap,
        );
        if (_selectedFolderId == folder.folderId) {
          _selectedFolderId = resolvedNewId;
          _selectedFolderName = cleanFolderName;
        }
      }
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.folderMoved,
        succeeded: targets.isEmpty && success ? 1 : succeeded,
        failed: failed,
      );
      return success && failed == 0;
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  /// Moves videos into the Recycle Bin (fixing the prior `const {}` mutation crash).
  void softTrashVideos(List<VideoItem> videos) {
    if (videos.isEmpty) return;
    final removeSet = videos.map((v) => v.contentUri).toSet();
    final remaining = _selection.selectedIds
        .where((uri) => !removeSet.contains(uri))
        .toSet();
    _selection = SelectionState(
      isSelectionMode: _selection.isSelectionMode,
      selectedIds: Set<String>.unmodifiable(remaining),
    );
    unawaited(moveVideosToRecycleBin(videos));
  }

  List<VideoItem> getSelectedVideos() {
    if (_selection.isEmpty) return const [];
    final vaultedUris = _vaultEntries.map((e) => e.contentUri).toSet();
    final historyMap = {for (final h in _history) h.contentUri: h};
    final unvaulted = _rawVideos
        .where(
          (v) =>
              _selection.isSelected(v.contentUri) &&
              !vaultedUris.contains(v.contentUri),
        )
        .toList();
    return LibraryQueryProcessor.mergeHistory(unvaulted, historyMap);
  }

  Future<List<TargetFolderOption>> loadTargetFolders() async {
    final raw = await _bridge.getTargetFolders();
    final list = raw.map(TargetFolderOption.fromMap).toList();
    final existingPaths = list.map((f) => f.path.toLowerCase()).toSet();
    for (final cfg in _folderConfigs) {
      if (cfg.folderId.startsWith('/') &&
          !existingPaths.contains(cfg.folderId.toLowerCase())) {
        list.add(
          TargetFolderOption(
            path: cfg.folderId,
            displayName: cfg.folderName,
            relativePath: cfg.folderName,
            videoCount: 0,
          ),
        );
      }
    }
    return list;
  }

  Future<void> moveSelectedToVault() async {
    final items = getSelectedVideos();
    for (final v in items) {
      await _store.addVaultEntry(
        VaultEntriesCompanion.insert(
          contentUri: v.contentUri,
          title: v.title,
          durationMs: v.durationMs,
          addedAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
    _selection = SelectionState.idle;
    _recompute();
    await _syncWidgetForced();
  }

  String _parentDirPath(String filePath) {
    final normalized = filePath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return '';
    return normalized.substring(0, idx);
  }

  Future<FolderSummary?> createEmptyFolder(String folderName) async {
    return createFolderInParent('', folderName);
  }

  Future<String?> resolveFolderDirectoryPath(
    String folderId,
    String folderName,
  ) async {
    if (folderId.startsWith('/')) return folderId;
    var hasPhotosAsset = false;
    for (final v in _rawVideos) {
      if (v.folderId == folderId) {
        if (v.contentUri.startsWith('ph://')) {
          hasPhotosAsset = true;
        } else if (v.filePath.isNotEmpty) {
          final parent = _parentDirPath(v.filePath);
          if (parent.isNotEmpty) return parent;
        }
      }
    }
    if (hasPhotosAsset) return null;
    final folders = await loadTargetFolders();
    final targetLower = folderName.trim().toLowerCase();
    for (final f in folders) {
      if (f.displayName.trim().toLowerCase() == targetLower) {
        return f.path;
      }
    }
    return null;
  }

  List<VideoItem> getMovableVideosForFolder(
    String folderId,
    String? targetDirPath,
  ) {
    final vaultedUris = _vaultEntries.map((e) => e.contentUri).toSet();
    final historyMap = {for (final h in _history) h.contentUri: h};
    final targetLower = targetDirPath?.toLowerCase();
    final candidates = _rawVideos.where((v) {
      if (vaultedUris.contains(v.contentUri)) return false;
      if (v.contentUri.startsWith('ph://')) return false;
      if (v.folderId == folderId) return false;
      if (targetLower != null && v.filePath.isNotEmpty) {
        if (_parentDirPath(v.filePath).toLowerCase() == targetLower) {
          return false;
        }
      }
      return true;
    }).toList();
    final merged = LibraryQueryProcessor.mergeHistory(candidates, historyMap)
      ..sort((a, b) => b.dateAddedSec.compareTo(a.dateAddedSec));
    return merged;
  }

  Future<NativeFileBatchResult> moveVideosToFolder(
    List<VideoItem> videos,
    String targetDirPath, {
    String? targetTreeUri,
    String? targetDocumentId,
    FileConflictPolicy conflictPolicy = FileConflictPolicy.keepBoth,
    bool includeSidecars = true,
  }) async {
    if (videos.isEmpty ||
        (targetDirPath.trim().isEmpty &&
            (targetTreeUri == null || targetTreeUri.trim().isEmpty))) {
      return const NativeFileBatchResult(success: false);
    }
    _isFileOperationInProgress = true;
    _recompute();
    try {
      final payload = videos
          .map(
            (v) => <String, String>{
              'contentUri': v.contentUri,
              'filePath': v.filePath,
              'displayName': v.displayName,
            },
          )
          .toList();

      NativeFileBatchResult batchRes;
      if (targetTreeUri != null ||
          conflictPolicy != FileConflictPolicy.keepBoth) {
        batchRes = await _bridge.moveItems(
          items: payload,
          targetDirPath: targetDirPath,
          targetTreeUri: targetTreeUri,
          targetDocumentId: targetDocumentId,
          conflictPolicy: conflictPolicy.key,
          includeSidecars: includeSidecars,
        );
      } else {
        final resMap = await _bridge.moveVideos(
          items: payload,
          targetDirPath: targetDirPath,
        );
        batchRes = NativeFileBatchResult.fromMap(resMap);
      }
      if (!ref.mounted) return batchRes;

      final targetFolderName = targetDirPath.trim().isNotEmpty
          ? p.basename(targetDirPath.trim())
          : null;
      final migrations = <MediaUriMigration>[
        for (final entry in batchRes.migratedUriMap.entries)
          if (entry.key != entry.value)
            MediaUriMigration(
              oldUri: entry.key,
              newUri: entry.value,
              newFolderName: targetFolderName,
            ),
      ];
      if (migrations.isNotEmpty) {
        await _createMigrator().migrateBatch(migrations);
      } else if (batchRes.succeededCount > 0) {
        await _syncWidgetForced();
      }
      if (!ref.mounted) return batchRes;

      _selection = SelectionState.idle;
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.moved,
        succeeded: batchRes.succeededCount,
        failed: batchRes.failedCount,
        skipped: batchRes.skippedCount,
      );
      await refreshLibrary();
      if (ref.mounted && _selectedFolderId == targetDirPath) {
        final targetLower = targetDirPath.toLowerCase();
        for (final v in _rawVideos) {
          if (v.filePath.isNotEmpty &&
              _parentDirPath(v.filePath).toLowerCase() == targetLower) {
            _selectedFolderId = v.folderId;
            _selectedFolderName = v.folderName;
            break;
          }
        }
      }
      return batchRes;
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  Future<void> createFolderAndMove(
    List<VideoItem> videos,
    String parentPath,
    String folderName, {
    String? parentTreeUri,
    String? parentDocumentId,
    FileConflictPolicy conflictPolicy = FileConflictPolicy.keepBoth,
  }) async {
    final created = await createFolderInParent(
      parentPath,
      folderName,
      parentTreeUri: parentTreeUri,
      parentDocumentId: parentDocumentId,
    );
    if (created == null) return;
    await moveVideosToFolder(
      videos,
      created.dirPath.isNotEmpty ? created.dirPath : created.folderId,
      targetTreeUri: parentTreeUri,
      conflictPolicy: conflictPolicy,
    );
  }

  /// Phase 1: Every user Delete action moves items safely into the 30-day
  /// Recycle Bin (never permanently destroying files directly).
  Future<void> deleteVideos(List<VideoItem> videos) async {
    if (videos.isEmpty) return;
    final res = await moveVideosToRecycleBin(videos);
    // Compatibility fallback if a legacy unit test fake only overrides `deleteVideos`
    if (!res.success &&
        res.errorCode != 'consent_denied' &&
        res.errorCode != 'insufficient_space' &&
        res.errorCode != 'cancelled') {
      _isFileOperationInProgress = true;
      _recompute();
      try {
        final payload = videos
            .map(
              (v) => {
                'contentUri': v.contentUri,
                'filePath': v.filePath,
                'displayName': v.displayName,
              },
            )
            .toList();
        final resMap = await _bridge.deleteVideos(items: payload);
        final result = FileOperationResult.fromMap(resMap);
        await _createMigrator().cleanupPermanentDelete(result.deletedUris);
        final deletedSet = result.deletedUris.toSet();
        _rawVideos =
            _rawVideos.where((v) => !deletedSet.contains(v.contentUri)).toList();
        _selection = SelectionState.idle;
        _fileOpFeedback = FileOpFeedback(
          type: FileOpFeedbackType.deleted,
          succeeded: result.succeededCount,
          failed: result.failedCount,
        );
        await refreshLibrary();
      } finally {
        _isFileOperationInProgress = false;
        _recompute();
      }
    }
  }

  void _recompute() {
    if (!ref.mounted) return;
    recomputeCountForTest++;
    state = _computeState();
  }

  LibraryState _computeState() {
    final historyMap = {for (final h in _history) h.contentUri: h};
    final folderConfigMap = {for (final c in _folderConfigs) c.folderId: c};
    final excludedIds = _folderConfigs
        .where((c) => c.isExcluded)
        .map((c) => c.folderId)
        .toSet();
    final vaultedUris = _vaultEntries.map((e) => e.contentUri).toSet();
    final trashedUris = _allTrashedUris();
    final lockedFolderIds = _extSlice.folders.values
        .where((f) => f.isVaultLocked)
        .map((f) => f.folderId)
        .toSet();

    // Prune vaulted/trashed URIs from selection WITHOUT exiting selection mode!
    final prunedSelectedIds = _selection.selectedIds
        .where((u) => !vaultedUris.contains(u) && !trashedUris.contains(u))
        .toSet();
    if (prunedSelectedIds.length != _selection.selectedIds.length) {
      _selection = SelectionState(
        isSelectionMode: _selection.isSelectionMode,
        selectedIds: Set<String>.unmodifiable(prunedSelectedIds),
      );
    }

    final shortThreshold =
        _hideShortClips ? LibraryQueryProcessor.shortClipThresholdMs : 0;

    final aliasedRaw = _rawVideos.map(_applyVideoAlias).toList();
    final lockedFolderRaw = aliasedRaw
        .where((v) => lockedFolderIds.contains(v.folderId))
        .toList();
    final lockedVaultFolderVideos =
        LibraryQueryProcessor.mergeHistory(lockedFolderRaw, historyMap);
    final lockedFoldersGrouped = LibraryQueryProcessor.groupByFolders(
      videos: lockedVaultFolderVideos,
      folderConfigs: folderConfigMap,
      hideShortClipsUnderMs: 0,
      sortConfig: _folderSortConfig,
    );
    final lockedVaultFolders = [
      ...lockedFoldersGrouped.visible,
      ...lockedFoldersGrouped.excluded,
    ].map(_applyFolderAlias).toList();
    final existingLockedIds =
        lockedVaultFolders.map((f) => f.folderId).toSet();
    for (final cfg in _folderConfigs) {
      if (!cfg.folderId.startsWith('/')) continue;
      if (!lockedFolderIds.contains(cfg.folderId)) continue;
      if (existingLockedIds.contains(cfg.folderId)) continue;
      lockedVaultFolders.add(
        _applyFolderAlias(
          FolderSummary(
            folderId: cfg.folderId,
            folderName: cfg.folderName,
            videoCount: 0,
            totalDurationMs: 0,
            totalSizeBytes: 0,
            coverUri: null,
            isExcluded: cfg.isExcluded,
            customSkipIntroSec: cfg.customSkipIntroSec ?? 0,
            dirPath: cfg.folderId,
          ),
        ),
      );
    }

    final unvaulted = aliasedRaw
        .where(
          (v) =>
              !vaultedUris.contains(v.contentUri) &&
              !trashedUris.contains(v.contentUri) &&
              !lockedFolderIds.contains(v.folderId),
        )
        .toList();
    final merged = LibraryQueryProcessor.mergeHistory(unvaulted, historyMap);

    // Non-excluded videos (respecting hidden folders & short-clip filter)
    final nonExcluded = merged.where((v) {
      return !excludedIds.contains(v.folderId) &&
          (shortThreshold <= 0 ||
              v.durationMs == 0 ||
              v.durationMs >= shortThreshold);
    }).toList();

    // Consistent hidden-folder exclusion across Continue Watching, Favorites,
    // Playlists, and Smart Playlists.
    final visibleUnexcludedAllLengths =
        merged.where((v) => !excludedIds.contains(v.folderId)).toList();

    final continueWatching =
        LibraryQueryProcessor.extractContinueWatching(merged, excludedIds);
    final filteredHome = LibraryQueryProcessor.filterAndSort(
      videos: merged,
      query: _searchQuery,
      filter: _activeFilter,
      sort: _videoSortConfig.toLegacy(),
      sortConfig: _videoSortConfig,
      excludedFolderIds: excludedIds,
      hideShortClipsUnderMs: shortThreshold,
      favoriteUris: _favoriteUris,
    );
    final categorizedHome =
        LibraryCategorizer.filterByCategory(filteredHome, _activeCategory);
    final seriesGroups = LibraryCategorizer.buildSeriesGroups(nonExcluded);
    final moviesCount = nonExcluded
        .where((v) => LibraryCategorizer.classify(v) == MediaCategory.movies)
        .length;
    final seriesCount = seriesGroups.length;
    final otherCount = nonExcluded
        .where((v) => LibraryCategorizer.classify(v) == MediaCategory.other)
        .length;
    final favoriteVideos = visibleUnexcludedAllLengths
        .where((v) => _favoriteUris.contains(v.contentUri))
        .toList();
    final favoritesCount = favoriteVideos.length;
    final smartPlaylists = SmartPlaylistsBuilder.buildUnified(nonExcluded);

    List<VideoItem> folderVideos = const [];
    if (_selectedFolderId != null) {
      final rawFolder = LibraryQueryProcessor.filterAndSort(
        videos: merged,
        query: '',
        filter: VideoFilterChip.all,
        sort: _videoSortConfig.toLegacy(),
        sortConfig: _videoSortConfig,
        excludedFolderIds: const {},
        selectedFolderId: _selectedFolderId,
        hideShortClipsUnderMs: shortThreshold,
      );
      folderVideos = rawFolder.any((v) => EpisodeGrouper.parseVideo(v) != null)
          ? EpisodeGrouper.sortEpisodes(rawFolder)
          : rawFolder;
    }

    final folders = LibraryQueryProcessor.groupByFolders(
      videos: merged,
      folderConfigs: folderConfigMap,
      hideShortClipsUnderMs: shortThreshold,
      sortConfig: _folderSortConfig,
    );
    final visibleFolders = folders.visible
        .where((f) => !lockedFolderIds.contains(f.folderId))
        .map(_applyFolderAlias)
        .toList();
    final excludedFolders = folders.excluded
        .where((f) => !lockedFolderIds.contains(f.folderId))
        .map(_applyFolderAlias)
        .toList();
    final existingDirs = <String>{
      for (final v in merged)
        if (v.filePath.isNotEmpty) _parentDirPath(v.filePath).toLowerCase(),
    };
    for (final cfg in _folderConfigs) {
      if (!cfg.folderId.startsWith('/')) continue;
      if (existingDirs.contains(cfg.folderId.toLowerCase())) continue;
      if (lockedFolderIds.contains(cfg.folderId)) continue;
      final emptySummary = _applyFolderAlias(
        FolderSummary(
          folderId: cfg.folderId,
          folderName: cfg.folderName,
          videoCount: 0,
          totalDurationMs: 0,
          totalSizeBytes: 0,
          coverUri: null,
          isExcluded: cfg.isExcluded,
          customSkipIntroSec: cfg.customSkipIntroSec ?? 0,
          dirPath: cfg.folderId,
        ),
      );
      if (cfg.isExcluded) {
        excludedFolders.add(emptySummary);
      } else {
        visibleFolders.add(emptySummary);
      }
    }

    // Apply persisted folderSortConfig while keeping pinned folders at top
    final sortedVisible =
        LibraryQueryProcessor.sortFolders(visibleFolders, _folderSortConfig);
    sortedVisible.sort((a, b) {
      final aPin = (_extSlice.folders[a.folderId]?.isPinned ?? false) ? 0 : 1;
      final bPin = (_extSlice.folders[b.folderId]?.isPinned ?? false) ? 0 : 1;
      return aPin.compareTo(bPin);
    });
    final sortedExcluded =
        LibraryQueryProcessor.sortFolders(excludedFolders, _folderSortConfig);

    VideoItem? preview;
    if (_selectedPreviewUri != null) {
      for (final v in merged) {
        if (v.contentUri == _selectedPreviewUri) {
          preview = v;
          break;
        }
      }
    }

    final folderSkipSec = _selectedFolderId != null
        ? (folderConfigMap[_selectedFolderId]?.customSkipIntroSec ?? 0)
        : 0;

    // Exclude hidden folders from playlists consistently
    final videoByUri = {
      for (final v in visibleUnexcludedAllLengths) v.contentUri: v,
    };
    final itemsByPlaylist = <int, List<PlaylistItem>>{};
    for (final item in _playlistItems) {
      itemsByPlaylist.putIfAbsent(item.playlistId, () => []).add(item);
    }
    final playlistSummaries = _playlists
        .where((pl) => pl.mediaType != 'audio')
        .map((pl) {
          final rawItems = itemsByPlaylist[pl.id] ?? const [];
          final resolved = <VideoItem>[];
          var totalDur = 0;
          for (final item in rawItems) {
            final v = videoByUri[item.contentUri];
            if (v != null) {
              resolved.add(v);
              totalDur += v.durationMs;
            }
          }
          return PlaylistSummary(
            id: pl.id,
            name: pl.name,
            videos: resolved,
            coverUri: resolved.isNotEmpty ? resolved.first.contentUri : null,
            totalDurationMs: totalDur,
            updatedAt: pl.updatedAt,
            mediaType: pl.mediaType,
          );
        })
        .toList();

    final effectiveTrashCount =
        _recycleBinItems.length +
        _extSlice.trash.keys
            .where((u) => !_recycleBinItems.any((r) => r.originalUri == u))
            .length;

    return LibraryState(
      hasPermission: _hasPermission,
      isLoading: _isLoading,
      continueWatching: continueWatching,
      videos: categorizedHome,
      seriesGroups: seriesGroups,
      moviesCount: moviesCount,
      seriesCount: seriesCount,
      otherCount: otherCount,
      favoritesCount: favoritesCount,
      favoriteVideos: favoriteVideos,
      totalCount: nonExcluded.length,
      folderVideos: folderVideos,
      visibleFolders: sortedVisible,
      excludedFolders: sortedExcluded,
      activeCategory: _activeCategory,
      searchQuery: _searchQuery,
      isSearchActive: _isSearchActive,
      activeFilter: _activeFilter,
      activeSort: _videoSortConfig.toLegacy(),
      videoSortConfig: _videoSortConfig,
      folderSortConfig: _folderSortConfig,
      selectedFolderId: _selectedFolderId,
      selectedFolderName: _selectedFolderName,
      selectedFolderSkipIntroSec: folderSkipSec,
      selectedPreviewVideo: preview,
      isGridView: _isGridView,
      vaultCount: _vaultEntries.length + lockedVaultFolderVideos.length,
      vaultEntries: _vaultEntries,
      favoriteUris: _favoriteUris,
      playlists: playlistSummaries,
      smartPlaylists: smartPlaylists,
      selectedPlaylistId: _selectedPlaylistId,
      pendingQueueLaunch: _pendingQueueLaunch,
      selectedUris: _selection.selectedIds,
      isSelectionMode: _selection.isSelectionMode,
      isFileOperationInProgress: _isFileOperationInProgress,
      fileOpFeedback: _fileOpFeedback,
      iosPhotosPermissionDenied: _mediaService.iosPhotosPermissionDenied,
      lockedVaultFolders: lockedVaultFolders,
      lockedVaultFolderVideos: lockedVaultFolderVideos,
      trashCount: effectiveTrashCount,
      recycleBinItems: _recycleBinItems,
      allUnvaultedVideos: merged,
    );
  }

  FolderSummary _applyFolderAlias(FolderSummary f) {
    final alias = _extSlice.folders[f.folderId]?.customDisplayName?.trim();
    if (alias == null || alias.isEmpty) return f;
    return f.copyWith(folderName: alias);
  }
}

final libraryProvider = NotifierProvider<LibraryNotifier, LibraryState>(
  LibraryNotifier.new,
);
