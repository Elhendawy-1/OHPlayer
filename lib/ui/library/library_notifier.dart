import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/oh_platform_bridge.dart';
import '../../data/db/oh_data_store.dart';
import '../../data/db/oh_database.dart';
import '../../data/media/episode_grouper.dart';
import '../../data/media/library_categorizer.dart';
import '../../data/media/library_query_processor.dart';
import '../../data/media/media_source_service.dart';
import '../../data/media/video_file_operation_math.dart';
import '../../data/media/video_models.dart';
import '../../data/prefs/user_preferences.dart';

enum FileOpFeedbackType { moved, deleted, folderCreated, createFolderFailed }

class FileOpFeedback {
  const FileOpFeedback({
    required this.type,
    this.succeeded = 0,
    this.failed = 0,
  });

  final FileOpFeedbackType type;
  final int succeeded;
  final int failed;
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
    this.selectedFolderId,
    this.selectedFolderName,
    this.selectedFolderSkipIntroSec = 0,
    this.selectedPreviewVideo,
    this.isGridView = false,
    this.vaultCount = 0,
    this.vaultEntries = const [],
    this.favoriteUris = const {},
    this.playlists = const [],
    this.selectedPlaylistId,
    this.pendingQueueLaunch,
    this.selectedUris = const {},
    this.isFileOperationInProgress = false,
    this.fileOpFeedback,
    this.iosPhotosPermissionDenied = false,
  });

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
  final String? selectedFolderId;
  final String? selectedFolderName;
  final int selectedFolderSkipIntroSec;
  final VideoItem? selectedPreviewVideo;
  final bool isGridView;
  final int vaultCount;
  final List<VaultEntry> vaultEntries;
  final Set<String> favoriteUris;
  final List<PlaylistSummary> playlists;
  final int? selectedPlaylistId;
  final ({VideoItem video, List<VideoItem> queue, bool isSequentialQueue})?
      pendingQueueLaunch;
  final Set<String> selectedUris;
  final bool isFileOperationInProgress;
  final FileOpFeedback? fileOpFeedback;
  final bool iosPhotosPermissionDenied;

  bool get isSelectionMode => selectedUris.isNotEmpty;
}

class LibraryNotifier extends Notifier<LibraryState> {
  List<VideoItem> _rawVideos = const [];
  List<VideoHistory> _history = const [];
  List<FolderConfig> _folderConfigs = const [];
  List<VaultEntry> _vaultEntries = const [];
  Set<String> _favoriteUris = const {};
  List<Playlist> _playlists = const [];
  List<PlaylistItem> _playlistItems = const [];
  int? _selectedPlaylistId;
  ({VideoItem video, List<VideoItem> queue, bool isSequentialQueue})?
      _pendingQueueLaunch;

  bool _hasPermission = false;
  bool _isLoading = true;
  MediaCategory _activeCategory = MediaCategory.all;
  String _searchQuery = '';
  bool _isSearchActive = false;
  VideoFilterChip _activeFilter = VideoFilterChip.all;
  VideoSortOption _activeSort = VideoSortOption.dateDesc;
  String? _selectedFolderId;
  String? _selectedFolderName;
  String? _selectedPreviewUri;
  bool _isGridView = false;
  bool _hideShortClips = true;
  Set<String> _selectedUris = const {};
  bool _isFileOperationInProgress = false;
  FileOpFeedback? _fileOpFeedback;

  StreamSubscription<List<VideoHistory>>? _historySub;
  StreamSubscription<List<FolderConfig>>? _foldersSub;
  StreamSubscription<List<VaultEntry>>? _vaultSub;
  StreamSubscription<Set<String>>? _favoritesSub;
  StreamSubscription<List<Playlist>>? _playlistsSub;
  StreamSubscription<List<PlaylistItem>>? _playlistItemsSub;
  StreamSubscription<Map<String, dynamic>>? _eventsSub;
  Timer? _mediaChangedDebounce;
  int _scanGeneration = 0;

  OHDataStore get _store => ref.read(dataStoreProvider);
  OHPlatformBridge get _bridge => ref.read(platformBridgeProvider);
  MediaSourceService get _mediaService => ref.read(mediaSourceServiceProvider);

  @override
  LibraryState build() {
    final store = ref.watch(dataStoreProvider);
    final bridge = ref.watch(platformBridgeProvider);
    _hideShortClips =
        ref.read(userPreferencesProvider).value?.hideShortClips ?? true;
    ref.listen<bool>(
      userPreferencesProvider.select(
        (asyncVal) => asyncVal.value?.hideShortClips ?? true,
      ),
      (_, next) {
        if (_hideShortClips != next) {
          _hideShortClips = next;
          _recompute();
        }
      },
    );

    _mediaChangedDebounce?.cancel();
    _historySub?.cancel();
    _foldersSub?.cancel();
    _vaultSub?.cancel();
    _favoritesSub?.cancel();
    _playlistsSub?.cancel();
    _playlistItemsSub?.cancel();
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
      _mediaChangedDebounce?.cancel();
    _historySub?.cancel();
      _foldersSub?.cancel();
      _vaultSub?.cancel();
      _favoritesSub?.cancel();
      _playlistsSub?.cancel();
      _playlistItemsSub?.cancel();
      _eventsSub?.cancel();
    });

    Future.microtask(checkPermissionAndLoad);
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
      if (gen != _scanGeneration) return;
      _rawVideos = scanned;
    } catch (_) {
      if (gen != _scanGeneration) return;
      _rawVideos = const [];
    } finally {
      if (gen == _scanGeneration) {
        _isLoading = false;
        _recompute();
      }
    }
  }

  Future<void> pickSingleFile() async {
    final picked = await _mediaService.pickSingleVideoFile();
    if (picked != null) {
      _rawVideos = [picked, ..._rawVideos.where((v) => v.contentUri != picked.contentUri)];
      _selectedPreviewUri = picked.contentUri;
      _recompute();
    }
  }

  Future<void> importIosFiles() async {
    final count = await _mediaService.importFilesToIosDocuments();
    if (count > 0) {
      await refreshLibrary();
    }
  }

  void setCategory(MediaCategory category) {
    _activeCategory = category;
    _selectedUris = const {};
    _recompute();
  }

  void toggleSearch(bool active) {
    _isSearchActive = active;
    if (!active) _searchQuery = '';
    _selectedUris = const {};
    _recompute();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _selectedUris = const {};
    _recompute();
  }

  void setFilter(VideoFilterChip filter) {
    _activeFilter = filter;
    _selectedUris = const {};
    _recompute();
  }

  void setSort(VideoSortOption sort) {
    _activeSort = sort;
    _recompute();
  }

  void toggleGridView() {
    _isGridView = !_isGridView;
    _recompute();
  }

  void selectFolder(FolderSummary? folder) {
    _selectedFolderId = folder?.folderId;
    _selectedFolderName = folder?.folderName;
    _selectedUris = const {};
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
    if (!folder.isExcluded && _selectedFolderId == folder.folderId) {
      _selectedFolderId = null;
      _selectedFolderName = null;
      _recompute();
    }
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
    if (_selectedPreviewUri == video.contentUri ||
        _selectedUris.contains(video.contentUri)) {
      if (_selectedPreviewUri == video.contentUri) {
        _selectedPreviewUri = null;
      }
      if (_selectedUris.contains(video.contentUri)) {
        final next = Set<String>.of(_selectedUris)..remove(video.contentUri);
        _selectedUris = next;
      }
      _recompute();
    }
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
      ),
    );
  }

  Future<void> removeFromVault(String contentUri) async {
    await _store.removeVaultEntry(contentUri);
  }

  Future<void> clearWatchHistory() async {
    await _store.clearHistory();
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

  // --- Multi-Select & File Operations (H5) ---
  void toggleSelectVideo(String uri) {
    final next = Set<String>.of(_selectedUris);
    if (!next.add(uri)) {
      next.remove(uri);
    }
    _selectedUris = next;
    _recompute();
  }

  void enterSelectionWith(VideoItem video) {
    _selectedUris = {video.contentUri};
    _recompute();
  }

  void selectAllVisible() {
    final visibleList =
        _selectedFolderId != null ? state.folderVideos : state.videos;
    _selectedUris = visibleList.map((v) => v.contentUri).toSet();
    _recompute();
  }

  void clearSelection() {
    if (_selectedUris.isEmpty) return;
    _selectedUris = const {};
    _recompute();
  }

  void clearFileOpFeedback() {
    if (_fileOpFeedback == null) return;
    _fileOpFeedback = null;
    _recompute();
  }

  List<VideoItem> folderPlaylistFor(String folderId) {
    if (folderId.isEmpty) return const [];
    final vaultedUris = _vaultEntries.map((e) => e.contentUri).toSet();
    final historyMap = {for (final h in _history) h.contentUri: h};
    final inFolder = _rawVideos
        .where(
          (v) =>
              v.folderId == folderId && !vaultedUris.contains(v.contentUri),
        )
        .toList();
    return LibraryQueryProcessor.mergeHistory(inFolder, historyMap);
  }

  List<VideoItem> getSelectedVideos() {
    if (_selectedUris.isEmpty) return const [];
    final vaultedUris = _vaultEntries.map((e) => e.contentUri).toSet();
    final historyMap = {for (final h in _history) h.contentUri: h};
    final unvaulted = _rawVideos
        .where(
          (v) =>
              _selectedUris.contains(v.contentUri) &&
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
    _selectedUris = const {};
    _recompute();
  }

  String _parentDirPath(String filePath) {
    final normalized = filePath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return '';
    return normalized.substring(0, idx);
  }

  Future<FolderSummary?> createEmptyFolder(String folderName) async {
    final clean = VideoFileOperationMath.sanitizeFolderName(folderName);
    if (clean.isEmpty) return null;
    final createdMap = await _bridge.createVideoFolder(
      parentPath: '',
      folderName: clean,
    );
    if (createdMap == null) {
      _fileOpFeedback = const FileOpFeedback(
        type: FileOpFeedbackType.createFolderFailed,
      );
      _recompute();
      return null;
    }
    final created = TargetFolderOption.fromMap(createdMap);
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
    );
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

  Future<void> moveVideosToFolder(
    List<VideoItem> videos,
    String targetDirPath,
  ) async {
    if (videos.isEmpty || targetDirPath.trim().isEmpty) return;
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
      final resMap = await _bridge.moveVideos(
        items: payload,
        targetDirPath: targetDirPath,
      );
      final result = FileOperationResult.fromMap(resMap);
      for (final entry in result.movedUriMap.entries) {
        if (entry.key != entry.value) {
          await _store.migrateVideoUri(entry.key, entry.value);
        }
      }
      _selectedUris = const {};
      _fileOpFeedback = FileOpFeedback(
        type: FileOpFeedbackType.moved,
        succeeded: result.succeededCount,
        failed: result.failedCount,
      );
      await refreshLibrary();
      if (_selectedFolderId == targetDirPath) {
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
    } finally {
      _isFileOperationInProgress = false;
      _recompute();
    }
  }

  Future<void> createFolderAndMove(
    List<VideoItem> videos,
    String parentPath,
    String folderName,
  ) async {
    final clean = VideoFileOperationMath.sanitizeFolderName(folderName);
    if (clean.isEmpty) return;
    final createdMap = await _bridge.createVideoFolder(
      parentPath: parentPath,
      folderName: clean,
    );
    if (createdMap == null) {
      _fileOpFeedback = const FileOpFeedback(
        type: FileOpFeedbackType.createFolderFailed,
      );
      _recompute();
      return;
    }
    final created = TargetFolderOption.fromMap(createdMap);
    await moveVideosToFolder(videos, created.path);
  }

  Future<void> deleteVideos(List<VideoItem> videos) async {
    if (videos.isEmpty) return;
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
      for (final uri in result.deletedUris) {
        await _store.deleteVideoMetadata(uri);
      }
      final deletedSet = result.deletedUris.toSet();
      _rawVideos =
          _rawVideos.where((v) => !deletedSet.contains(v.contentUri)).toList();
      _selectedUris = const {};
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

  void _recompute() {
    if (!ref.mounted) return;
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
    final prunedSelection =
        _selectedUris.where((u) => !vaultedUris.contains(u)).toSet();
    final shortThreshold =
        _hideShortClips ? LibraryQueryProcessor.shortClipThresholdMs : 0;

    final unvaulted =
        _rawVideos.where((v) => !vaultedUris.contains(v.contentUri)).toList();
    final merged = LibraryQueryProcessor.mergeHistory(unvaulted, historyMap);
    final nonExcluded = merged.where((v) {
      return !excludedIds.contains(v.folderId) &&
          (shortThreshold <= 0 ||
              v.durationMs == 0 ||
              v.durationMs >= shortThreshold);
    }).toList();

    final continueWatching =
        LibraryQueryProcessor.extractContinueWatching(merged, excludedIds);
    final filteredHome = LibraryQueryProcessor.filterAndSort(
      videos: merged,
      query: _searchQuery,
      filter: _activeFilter,
      sort: _activeSort,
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
    final favoriteVideos = merged
        .where((v) => _favoriteUris.contains(v.contentUri))
        .toList();
    final favoritesCount = favoriteVideos.length;

    List<VideoItem> folderVideos = const [];
    if (_selectedFolderId != null) {
      final rawFolder = LibraryQueryProcessor.filterAndSort(
        videos: merged,
        query: '',
        filter: VideoFilterChip.all,
        sort: _activeSort,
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
    );
    final visibleFolders = List<FolderSummary>.of(folders.visible);
    final excludedFolders = List<FolderSummary>.of(folders.excluded);
    final existingDirs = <String>{
      for (final v in merged)
        if (v.filePath.isNotEmpty) _parentDirPath(v.filePath).toLowerCase(),
    };
    for (final cfg in _folderConfigs) {
      if (!cfg.folderId.startsWith('/')) continue;
      if (existingDirs.contains(cfg.folderId.toLowerCase())) continue;
      final emptySummary = FolderSummary(
        folderId: cfg.folderId,
        folderName: cfg.folderName,
        videoCount: 0,
        totalDurationMs: 0,
        totalSizeBytes: 0,
        coverUri: null,
        isExcluded: cfg.isExcluded,
        customSkipIntroSec: cfg.customSkipIntroSec ?? 0,
      );
      if (cfg.isExcluded) {
        excludedFolders.add(emptySummary);
      } else {
        visibleFolders.add(emptySummary);
      }
    }
    visibleFolders.sort(
      (a, b) => a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase()),
    );
    excludedFolders.sort(
      (a, b) => a.folderName.toLowerCase().compareTo(b.folderName.toLowerCase()),
    );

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

    final videoByUri = {for (final v in merged) v.contentUri: v};
    final itemsByPlaylist = <int, List<PlaylistItem>>{};
    for (final item in _playlistItems) {
      itemsByPlaylist.putIfAbsent(item.playlistId, () => []).add(item);
    }
    final playlistSummaries = _playlists.map((pl) {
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
      );
    }).toList();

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
      visibleFolders: visibleFolders,
      excludedFolders: excludedFolders,
      activeCategory: _activeCategory,
      searchQuery: _searchQuery,
      isSearchActive: _isSearchActive,
      activeFilter: _activeFilter,
      activeSort: _activeSort,
      selectedFolderId: _selectedFolderId,
      selectedFolderName: _selectedFolderName,
      selectedFolderSkipIntroSec: folderSkipSec,
      selectedPreviewVideo: preview,
      isGridView: _isGridView,
      vaultCount: _vaultEntries.length,
      vaultEntries: _vaultEntries,
      favoriteUris: _favoriteUris,
      playlists: playlistSummaries,
      selectedPlaylistId: _selectedPlaylistId,
      pendingQueueLaunch: _pendingQueueLaunch,
      selectedUris: prunedSelection,
      isFileOperationInProgress: _isFileOperationInProgress,
      fileOpFeedback: _fileOpFeedback,
      iosPhotosPermissionDenied: _mediaService.iosPhotosPermissionDenied,
    );
  }
}

final libraryProvider = NotifierProvider<LibraryNotifier, LibraryState>(
  LibraryNotifier.new,
);
