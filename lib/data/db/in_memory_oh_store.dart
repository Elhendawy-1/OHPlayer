import 'dart:async';

import 'oh_data_store.dart';
import 'oh_database.dart';

/// Pure-Dart in-memory [OHDataStore] used for Web visual QA previews
/// and fast unit tests where native SQLite FFI is unavailable.
class InMemoryOHStore implements OHDataStore {
  final Map<String, VideoHistory> _history = {};
  final Map<String, FolderConfig> _folders = {};
  final Map<String, AudioFolderConfig> _audioFolders = {};
  final Map<String, BluetoothDelay> _btDelays = {};
  final Map<int, VideoBookmark> _bookmarks = {};
  final Map<String, VaultEntry> _vault = {};
  final Set<String> _favorites = {};
  final Map<int, Playlist> _playlists = {};
  final Map<int, PlaylistItem> _playlistItems = {};
  final Map<String, RecycleBinItem> _recycleBin = {};
  final Map<String, ExternalStorageGrant> _storageGrants = {};
  final Map<String, BackgroundTask> _backgroundTasks = {};
  final Map<String, MediaTranscript> _mediaTranscripts = {};
  int _nextBookmarkId = 1;
  int _nextPlaylistId = 1;
  int _nextPlaylistItemId = 1;

  final _historyCtrl = StreamController<List<VideoHistory>>.broadcast();
  final _foldersCtrl = StreamController<List<FolderConfig>>.broadcast();
  final _audioFoldersCtrl =
      StreamController<List<AudioFolderConfig>>.broadcast();
  final _btCtrl = StreamController<List<BluetoothDelay>>.broadcast();
  final _bookmarksCtrl = StreamController<List<VideoBookmark>>.broadcast();
  final _vaultCtrl = StreamController<List<VaultEntry>>.broadcast();
  final _favoritesCtrl = StreamController<Set<String>>.broadcast();
  final _playlistsCtrl = StreamController<List<Playlist>>.broadcast();
  final _playlistItemsCtrl = StreamController<List<PlaylistItem>>.broadcast();
  final _recycleBinCtrl = StreamController<List<RecycleBinItem>>.broadcast();
  final _storageGrantsCtrl =
      StreamController<List<ExternalStorageGrant>>.broadcast();
  final _backgroundTasksCtrl =
      StreamController<List<BackgroundTask>>.broadcast();
  final _mediaTranscriptsCtrl =
      StreamController<List<MediaTranscript>>.broadcast();

  Stream<T> _withInitial<T>(T Function() snapshot, Stream<T> updates) async* {
    yield snapshot();
    yield* updates;
  }

  List<VideoHistory> _sortedHistory() {
    final list = _history.values.toList()
      ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
    return list;
  }

  List<VideoHistory> _recentHistory({int limit = 20, String? mediaType}) {
    final safeLimit = limit < 1 ? 1 : limit;
    final list = _sortedHistory().where((h) {
      if (mediaType != null && mediaType.isNotEmpty) {
        return h.mediaType == mediaType;
      }
      return true;
    }).take(safeLimit);
    return list.toList();
  }

  List<AudioFolderConfig> _sortedAudioFolders() {
    final list = _audioFolders.values.toList()
      ..sort((a, b) => a.folderName.compareTo(b.folderName));
    return list;
  }

  List<VideoBookmark> _sortedBookmarks(String contentUri) {
    final list = _bookmarks.values
        .where((b) => b.contentUri == contentUri)
        .toList()
      ..sort((a, b) => a.positionMs.compareTo(b.positionMs));
    return list;
  }

  List<VaultEntry> _sortedVault() {
    final list = _vault.values.toList()
      ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
    return list;
  }

  List<Playlist> _sortedPlaylists({String? mediaType}) {
    final list = _playlists.values.where((p) {
      if (mediaType == null) return true;
      return p.mediaType == mediaType;
    }).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  List<PlaylistItem> _sortedPlaylistItems() {
    final list = _playlistItems.values.toList()
      ..sort((a, b) {
        final cmp = a.position.compareTo(b.position);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    return list;
  }

  List<RecycleBinItem> _sortedRecycleBin() {
    final list = _recycleBin.values.toList()
      ..sort((a, b) => b.deletedAt.compareTo(a.deletedAt));
    return list;
  }

  List<ExternalStorageGrant> _sortedStorageGrants() {
    final list = _storageGrants.values.toList()
      ..sort((a, b) => b.lastConnectedAt.compareTo(a.lastConnectedAt));
    return list;
  }

  List<BackgroundTask> _sortedBackgroundTasks() {
    final list = _backgroundTasks.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  List<MediaTranscript> _sortedMediaTranscripts({String? contentUri}) {
    final list = _mediaTranscripts.values.where((t) {
      if (contentUri == null) return true;
      return t.contentUri == contentUri;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  // --- Video & Audio History ---
  @override
  Future<void> upsertHistory(VideoHistoriesCompanion entry) async {
    final uri = entry.contentUri.value;
    final existing = _history[uri];
    _history[uri] = VideoHistory(
      contentUri: uri,
      title: entry.title.present ? entry.title.value : (existing?.title ?? ''),
      lastPositionMs: entry.lastPositionMs.present
          ? entry.lastPositionMs.value
          : (existing?.lastPositionMs ?? 0),
      durationMs: entry.durationMs.present
          ? entry.durationMs.value
          : (existing?.durationMs ?? 0),
      savedSpeed: entry.savedSpeed.present
          ? entry.savedSpeed.value
          : (existing?.savedSpeed ?? 1.0),
      audioTrackId: entry.audioTrackId.present
          ? entry.audioTrackId.value
          : existing?.audioTrackId,
      subtitleTrackId: entry.subtitleTrackId.present
          ? entry.subtitleTrackId.value
          : existing?.subtitleTrackId,
      subtitleDelayMs: entry.subtitleDelayMs.present
          ? entry.subtitleDelayMs.value
          : (existing?.subtitleDelayMs ?? 0),
      lastPlayedAt: entry.lastPlayedAt.present
          ? entry.lastPlayedAt.value
          : (existing?.lastPlayedAt ?? 0),
      isCompleted: entry.isCompleted.present
          ? entry.isCompleted.value
          : (existing?.isCompleted ?? false),
      mediaType: entry.mediaType.present
          ? entry.mediaType.value
          : (existing?.mediaType ?? 'video'),
      folderName: entry.folderName.present
          ? entry.folderName.value
          : (existing?.folderName ?? ''),
    );
    _historyCtrl.add(_sortedHistory());
  }

  @override
  Future<VideoHistory?> getHistory(String contentUri) async =>
      _history[contentUri];

  @override
  Stream<List<VideoHistory>> watchAllHistory() =>
      _withInitial(_sortedHistory, _historyCtrl.stream);

  @override
  Stream<List<VideoHistory>> watchRecentMediaHistory({
    int limit = 20,
    String? mediaType,
  }) =>
      _withInitial(
        () => _recentHistory(limit: limit, mediaType: mediaType),
        _historyCtrl.stream
            .map((_) => _recentHistory(limit: limit, mediaType: mediaType)),
      );

  @override
  Future<List<VideoHistory>> getRecentMediaHistory({
    int limit = 20,
    String? mediaType,
  }) async =>
      _recentHistory(limit: limit, mediaType: mediaType);

  @override
  Future<int> deleteHistoryByUri(String contentUri) async {
    final removed = _history.remove(contentUri) != null ? 1 : 0;
    if (removed > 0) _historyCtrl.add(_sortedHistory());
    return removed;
  }

  @override
  Future<int> clearHistory() async {
    final count = _history.length;
    _history.clear();
    _historyCtrl.add(const []);
    return count;
  }

  // --- Folder Config ---
  @override
  Future<void> upsertFolderConfig(FolderConfigsCompanion entry) async {
    final id = entry.folderId.value;
    final existing = _folders[id];
    _folders[id] = FolderConfig(
      folderId: id,
      folderName: entry.folderName.present
          ? entry.folderName.value
          : (existing?.folderName ?? id),
      isExcluded: entry.isExcluded.present
          ? entry.isExcluded.value
          : (existing?.isExcluded ?? false),
      customSkipIntroSec: entry.customSkipIntroSec.present
          ? entry.customSkipIntroSec.value
          : existing?.customSkipIntroSec,
    );
    _foldersCtrl.add(_folders.values.toList());
  }

  @override
  Stream<List<FolderConfig>> watchFolderConfigs() =>
      _withInitial(() => _folders.values.toList(), _foldersCtrl.stream);

  @override
  Future<FolderConfig?> getFolderConfig(String folderId) async =>
      _folders[folderId];

  @override
  Future<int> setFolderExcluded(String folderId, bool excluded) async {
    final existing = _folders[folderId];
    if (existing == null) {
      _folders[folderId] = FolderConfig(
        folderId: folderId,
        folderName: folderId,
        isExcluded: excluded,
      );
    } else {
      _folders[folderId] = existing.copyWith(isExcluded: excluded);
    }
    _foldersCtrl.add(_folders.values.toList());
    return 1;
  }

  @override
  Future<int> updateFolderSkipIntro(String folderId, int? skipIntroSec) async {
    final existing = _folders[folderId];
    if (existing == null) {
      _folders[folderId] = FolderConfig(
        folderId: folderId,
        folderName: folderId,
        isExcluded: false,
        customSkipIntroSec: skipIntroSec,
      );
    } else {
      _folders[folderId] = FolderConfig(
        folderId: existing.folderId,
        folderName: existing.folderName,
        isExcluded: existing.isExcluded,
        customSkipIntroSec: skipIntroSec,
      );
    }
    _foldersCtrl.add(_folders.values.toList());
    return 1;
  }

  @override
  Future<int> deleteFolderConfig(String folderId) async {
    final removed = _folders.remove(folderId) != null ? 1 : 0;
    if (removed > 0) {
      _foldersCtrl.add(_folders.values.toList());
    }
    return removed;
  }

  // --- Audio Folder Config ---
  @override
  Future<void> upsertAudioFolderConfig(
    AudioFolderConfigsCompanion entry,
  ) async {
    final id = entry.folderId.value;
    final existing = _audioFolders[id];
    _audioFolders[id] = AudioFolderConfig(
      folderId: id,
      folderName: entry.folderName.present
          ? entry.folderName.value
          : (existing?.folderName ?? id),
      folderPath: entry.folderPath.present
          ? entry.folderPath.value
          : (existing?.folderPath ?? ''),
      isIncluded: entry.isIncluded.present
          ? entry.isIncluded.value
          : (existing?.isIncluded ?? true),
      isExcluded: entry.isExcluded.present
          ? entry.isExcluded.value
          : (existing?.isExcluded ?? false),
      updatedAt: entry.updatedAt.present
          ? entry.updatedAt.value
          : (existing?.updatedAt ?? DateTime.now().millisecondsSinceEpoch),
    );
    _audioFoldersCtrl.add(_sortedAudioFolders());
  }

  @override
  Future<AudioFolderConfig?> getAudioFolderConfig(String folderId) async =>
      _audioFolders[folderId];

  @override
  Future<List<AudioFolderConfig>> getAllAudioFolderConfigs() async =>
      _sortedAudioFolders();

  @override
  Stream<List<AudioFolderConfig>> watchAudioFolderConfigs() =>
      _withInitial(_sortedAudioFolders, _audioFoldersCtrl.stream);

  @override
  Future<int> setAudioFolderFilter(
    String folderId, {
    required String folderName,
    String folderPath = '',
    required bool isIncluded,
    required bool isExcluded,
  }) async {
    if (folderId.isEmpty) return 0;
    final existing = _audioFolders[folderId];
    final now = DateTime.now().millisecondsSinceEpoch;
    _audioFolders[folderId] = AudioFolderConfig(
      folderId: folderId,
      folderName: folderName.isEmpty ? folderId : folderName,
      folderPath: folderPath.isNotEmpty
          ? folderPath
          : (existing?.folderPath ?? ''),
      isIncluded: isIncluded,
      isExcluded: isExcluded,
      updatedAt: now,
    );
    _audioFoldersCtrl.add(_sortedAudioFolders());
    return 1;
  }

  @override
  Future<int> deleteAudioFolderConfig(String folderId) async {
    final removed = _audioFolders.remove(folderId) != null ? 1 : 0;
    if (removed > 0) _audioFoldersCtrl.add(_sortedAudioFolders());
    return removed;
  }

  // --- Bluetooth A/V Delay ---
  @override
  Future<int> getBluetoothDelay(String deviceName) async =>
      _btDelays[deviceName]?.delayMs ?? 0;

  @override
  Future<void> setBluetoothDelay(String deviceName, int delayMs) async {
    _btDelays[deviceName] = BluetoothDelay(
      deviceName: deviceName,
      delayMs: delayMs.clamp(-2000, 2000),
    );
    _btCtrl.add(_btDelays.values.toList());
  }

  @override
  Stream<List<BluetoothDelay>> watchBluetoothDelays() =>
      _withInitial(() => _btDelays.values.toList(), _btCtrl.stream);

  // --- Custom Named Bookmarks ---
  @override
  Future<int> addBookmark({
    required String contentUri,
    required int positionMs,
    required String label,
    int? createdAtMs,
  }) async {
    final id = _nextBookmarkId++;
    _bookmarks[id] = VideoBookmark(
      id: id,
      contentUri: contentUri,
      positionMs: positionMs,
      label: label.trim().isEmpty ? 'Marker' : label.trim(),
      createdAt: createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
    );
    _bookmarksCtrl.add(_bookmarks.values.toList());
    return id;
  }

  @override
  Future<int> renameBookmark(int id, String newLabel) async {
    final clean = newLabel.trim();
    if (clean.isEmpty) return 0;
    final existing = _bookmarks[id];
    if (existing == null) return 0;
    _bookmarks[id] = existing.copyWith(label: clean);
    _bookmarksCtrl.add(_bookmarks.values.toList());
    return 1;
  }

  @override
  Future<int> deleteBookmark(int id) async {
    final removed = _bookmarks.remove(id) != null ? 1 : 0;
    if (removed > 0) _bookmarksCtrl.add(_bookmarks.values.toList());
    return removed;
  }

  @override
  Stream<List<VideoBookmark>> watchAllBookmarks() => _withInitial(() => _bookmarks.values.toList(), _bookmarksCtrl.stream);

  @override
  Future<List<VideoBookmark>> getBookmarksByUri(String contentUri) async =>
      _sortedBookmarks(contentUri);

  @override
  Stream<List<VideoBookmark>> watchBookmarksForVideo(String contentUri) =>
      _withInitial(
        () => _sortedBookmarks(contentUri),
        _bookmarksCtrl.stream.map((_) => _sortedBookmarks(contentUri)),
      );

  // --- Private Vault ---
  @override
  Future<void> addVaultEntry(VaultEntriesCompanion entry) async {
    final uri = entry.contentUri.value;
    _vault[uri] = VaultEntry(
      contentUri: uri,
      title: entry.title.value,
      durationMs: entry.durationMs.value,
      addedAt: entry.addedAt.value,
    );
    _vaultCtrl.add(_sortedVault());
  }

  @override
  Future<int> removeVaultEntry(String contentUri) async {
    final removed = _vault.remove(contentUri) != null ? 1 : 0;
    if (removed > 0) _vaultCtrl.add(_sortedVault());
    return removed;
  }

  @override
  Future<List<VaultEntry>> getAllVaultEntries() async => _sortedVault();

  @override
  Stream<List<VaultEntry>> watchVaultEntries() =>
      _withInitial(_sortedVault, _vaultCtrl.stream);

  // --- Favorites ---
  @override
  Future<bool> toggleFavorite(String contentUri) async {
    if (contentUri.isEmpty) return false;
    final added = _favorites.add(contentUri);
    if (!added) {
      _favorites.remove(contentUri);
    }
    _favoritesCtrl.add(Set<String>.of(_favorites));
    return added;
  }

  @override
  Stream<Set<String>> watchFavoriteUris() => _withInitial(
        () => Set<String>.of(_favorites),
        _favoritesCtrl.stream,
      );

  // --- Playlists ---
  @override
  Future<int> createPlaylist(String name, {String mediaType = 'video'}) async {
    final clean = name.trim();
    final safeType = mediaType == 'audio' ? 'audio' : 'video';
    final id = _nextPlaylistId++;
    final now = DateTime.now().millisecondsSinceEpoch;
    _playlists[id] = Playlist(
      id: id,
      name: clean.isEmpty ? 'Playlist' : clean,
      createdAt: now,
      updatedAt: now,
      mediaType: safeType,
    );
    _playlistsCtrl.add(_sortedPlaylists());
    return id;
  }

  @override
  Future<int> renamePlaylist(int playlistId, String newName) async {
    final clean = newName.trim();
    if (clean.isEmpty) return 0;
    final existing = _playlists[playlistId];
    if (existing == null) return 0;
    _playlists[playlistId] = existing.copyWith(
      name: clean,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _playlistsCtrl.add(_sortedPlaylists());
    return 1;
  }

  @override
  Future<int> deletePlaylist(int playlistId) async {
    _playlistItems.removeWhere((_, item) => item.playlistId == playlistId);
    final removed = _playlists.remove(playlistId) != null ? 1 : 0;
    _playlistItemsCtrl.add(_sortedPlaylistItems());
    _playlistsCtrl.add(_sortedPlaylists());
    return removed;
  }

  @override
  Stream<List<Playlist>> watchPlaylists() =>
      _withInitial(_sortedPlaylists, _playlistsCtrl.stream);

  @override
  Future<List<Playlist>> getPlaylistsByMediaType(String mediaType) async {
    final safeType = mediaType == 'audio' ? 'audio' : 'video';
    return _sortedPlaylists(mediaType: safeType);
  }

  @override
  Stream<List<Playlist>> watchPlaylistsByMediaType(String mediaType) {
    final safeType = mediaType == 'audio' ? 'audio' : 'video';
    return _withInitial(
      () => _sortedPlaylists(mediaType: safeType),
      _playlistsCtrl.stream.map((_) => _sortedPlaylists(mediaType: safeType)),
    );
  }

  @override
  Stream<List<PlaylistItem>> watchAllPlaylistItems() =>
      _withInitial(_sortedPlaylistItems, _playlistItemsCtrl.stream);

  @override
  Future<int> addVideosToPlaylist(
    int playlistId,
    List<String> contentUris,
  ) async {
    if (contentUris.isEmpty || !_playlists.containsKey(playlistId)) return 0;
    final existing = _playlistItems.values
        .where((i) => i.playlistId == playlistId)
        .toList();
    final existingSet = existing.map((e) => e.contentUri).toSet();
    var nextPos = existing.isEmpty
        ? 0
        : existing.map((e) => e.position).reduce((a, b) => a > b ? a : b) + 1;
    final now = DateTime.now().millisecondsSinceEpoch;
    var added = 0;
    for (final uri in contentUris) {
      if (uri.isEmpty || !existingSet.add(uri)) continue;
      final id = _nextPlaylistItemId++;
      _playlistItems[id] = PlaylistItem(
        id: id,
        playlistId: playlistId,
        contentUri: uri,
        position: nextPos++,
        addedAt: now,
      );
      added++;
    }
    if (added > 0) {
      _playlists[playlistId] = _playlists[playlistId]!.copyWith(updatedAt: now);
      _playlistItemsCtrl.add(_sortedPlaylistItems());
      _playlistsCtrl.add(_sortedPlaylists());
    }
    return added;
  }

  @override
  Future<int> removeVideoFromPlaylist(
    int playlistId,
    String contentUri,
  ) async {
    final before = _playlistItems.length;
    _playlistItems.removeWhere(
      (_, i) => i.playlistId == playlistId && i.contentUri == contentUri,
    );
    final removed = before - _playlistItems.length;
    if (removed > 0) {
      if (_playlists.containsKey(playlistId)) {
        _playlists[playlistId] = _playlists[playlistId]!
            .copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch);
        _playlistsCtrl.add(_sortedPlaylists());
      }
      _playlistItemsCtrl.add(_sortedPlaylistItems());
    }
    return removed;
  }

  @override
  Future<void> reorderPlaylistItem(
    int playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    final items = _playlistItems.values
        .where((i) => i.playlistId == playlistId)
        .toList()
      ..sort((a, b) {
        final cmp = a.position.compareTo(b.position);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    if (oldIndex < 0 ||
        oldIndex >= items.length ||
        newIndex < 0 ||
        newIndex >= items.length ||
        oldIndex == newIndex) {
      return;
    }
    final moved = items.removeAt(oldIndex);
    items.insert(newIndex, moved);
    for (var i = 0; i < items.length; i++) {
      _playlistItems[items[i].id] = items[i].copyWith(position: i);
    }
    if (_playlists.containsKey(playlistId)) {
      _playlists[playlistId] = _playlists[playlistId]!
          .copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch);
    }
    _playlistItemsCtrl.add(_sortedPlaylistItems());
    _playlistsCtrl.add(_sortedPlaylists());
  }

  // --- Recycle Bin ---
  RecycleBinItem _buildRecycleBinItem(RecycleBinItemsCompanion entry) {
    final id = entry.id.value;
    final existing = _recycleBin[id];
    return RecycleBinItem(
      id: id,
      originalUri: entry.originalUri.present
          ? entry.originalUri.value
          : (existing?.originalUri ?? ''),
      originalPath: entry.originalPath.present
          ? entry.originalPath.value
          : (existing?.originalPath ?? ''),
      originalParentPath: entry.originalParentPath.present
          ? entry.originalParentPath.value
          : (existing?.originalParentPath ?? ''),
      originalFolderName: entry.originalFolderName.present
          ? entry.originalFolderName.value
          : (existing?.originalFolderName ?? ''),
      displayName: entry.displayName.present
          ? entry.displayName.value
          : (existing?.displayName ?? ''),
      itemType: entry.itemType.present
          ? entry.itemType.value
          : (existing?.itemType ?? 'video'),
      mimeType: entry.mimeType.present
          ? entry.mimeType.value
          : (existing?.mimeType ?? ''),
      sizeBytes: entry.sizeBytes.present
          ? entry.sizeBytes.value
          : (existing?.sizeBytes ?? 0),
      durationMs: entry.durationMs.present
          ? entry.durationMs.value
          : (existing?.durationMs ?? 0),
      storageVolumeId: entry.storageVolumeId.present
          ? entry.storageVolumeId.value
          : (existing?.storageVolumeId ?? ''),
      storageTreeUri: entry.storageTreeUri.present
          ? entry.storageTreeUri.value
          : existing?.storageTreeUri,
      stagedPath: entry.stagedPath.present
          ? entry.stagedPath.value
          : (existing?.stagedPath ?? ''),
      childManifestJson: entry.childManifestJson.present
          ? entry.childManifestJson.value
          : (existing?.childManifestJson ?? '[]'),
      metadataSnapshotJson: entry.metadataSnapshotJson.present
          ? entry.metadataSnapshotJson.value
          : (existing?.metadataSnapshotJson ?? '{}'),
      deletedAt: entry.deletedAt.present
          ? entry.deletedAt.value
          : (existing?.deletedAt ?? 0),
      expiresAt: entry.expiresAt.present
          ? entry.expiresAt.value
          : (existing?.expiresAt ?? 0),
      trashMode: entry.trashMode.present
          ? entry.trashMode.value
          : (existing?.trashMode ?? 'app_staged'),
    );
  }

  @override
  Future<void> upsertRecycleBinItem(RecycleBinItemsCompanion entry) async {
    _recycleBin[entry.id.value] = _buildRecycleBinItem(entry);
    _recycleBinCtrl.add(_sortedRecycleBin());
  }

  @override
  Future<void> upsertRecycleBinItems(
    List<RecycleBinItemsCompanion> entries,
  ) async {
    if (entries.isEmpty) return;
    for (final entry in entries) {
      _recycleBin[entry.id.value] = _buildRecycleBinItem(entry);
    }
    _recycleBinCtrl.add(_sortedRecycleBin());
  }

  @override
  Future<RecycleBinItem?> getRecycleBinItem(String id) async => _recycleBin[id];

  @override
  Future<List<RecycleBinItem>> getAllRecycleBinItems() async =>
      _sortedRecycleBin();

  @override
  Stream<List<RecycleBinItem>> watchRecycleBinItems() =>
      _withInitial(_sortedRecycleBin, _recycleBinCtrl.stream);

  @override
  Future<List<RecycleBinItem>> getExpiredRecycleBinItems(int nowMs) async {
    final expired = _recycleBin.values
        .where((item) => item.expiresAt <= nowMs)
        .toList()
      ..sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
    return expired;
  }

  @override
  Future<int> deleteRecycleBinItem(String id) async {
    final removed = _recycleBin.remove(id) != null ? 1 : 0;
    if (removed > 0) _recycleBinCtrl.add(_sortedRecycleBin());
    return removed;
  }

  @override
  Future<int> deleteRecycleBinItems(List<String> ids) async {
    if (ids.isEmpty) return 0;
    var removed = 0;
    for (final id in ids) {
      if (_recycleBin.remove(id) != null) removed++;
    }
    if (removed > 0) _recycleBinCtrl.add(_sortedRecycleBin());
    return removed;
  }

  @override
  Future<int> clearRecycleBin() async {
    final count = _recycleBin.length;
    _recycleBin.clear();
    _recycleBinCtrl.add(const []);
    return count;
  }

  // --- External Storage Grants (SAF) ---
  @override
  Future<void> upsertExternalStorageGrant(
    ExternalStorageGrantsCompanion entry,
  ) async {
    final uri = entry.treeUri.value;
    final existing = _storageGrants[uri];
    _storageGrants[uri] = ExternalStorageGrant(
      treeUri: uri,
      volumeUuid: entry.volumeUuid.present
          ? entry.volumeUuid.value
          : (existing?.volumeUuid ?? ''),
      displayName: entry.displayName.present
          ? entry.displayName.value
          : (existing?.displayName ?? ''),
      storageType: entry.storageType.present
          ? entry.storageType.value
          : (existing?.storageType ?? 'external'),
      totalBytes: entry.totalBytes.present
          ? entry.totalBytes.value
          : (existing?.totalBytes ?? 0),
      availableBytes: entry.availableBytes.present
          ? entry.availableBytes.value
          : (existing?.availableBytes ?? 0),
      lastConnectedAt: entry.lastConnectedAt.present
          ? entry.lastConnectedAt.value
          : (existing?.lastConnectedAt ?? 0),
      createdAt: entry.createdAt.present
          ? entry.createdAt.value
          : (existing?.createdAt ?? 0),
    );
    _storageGrantsCtrl.add(_sortedStorageGrants());
  }

  @override
  Future<ExternalStorageGrant?> getExternalStorageGrant(String treeUri) async =>
      _storageGrants[treeUri];

  @override
  Future<List<ExternalStorageGrant>> getAllExternalStorageGrants() async =>
      _sortedStorageGrants();

  @override
  Stream<List<ExternalStorageGrant>> watchExternalStorageGrants() =>
      _withInitial(_sortedStorageGrants, _storageGrantsCtrl.stream);

  @override
  Future<int> updateExternalStorageGrantStats(
    String treeUri, {
    required int totalBytes,
    required int availableBytes,
    required int lastConnectedAt,
  }) async {
    final existing = _storageGrants[treeUri];
    if (existing == null) return 0;
    _storageGrants[treeUri] = existing.copyWith(
      totalBytes: totalBytes,
      availableBytes: availableBytes,
      lastConnectedAt: lastConnectedAt,
    );
    _storageGrantsCtrl.add(_sortedStorageGrants());
    return 1;
  }

  @override
  Future<int> deleteExternalStorageGrant(String treeUri) async {
    final removed = _storageGrants.remove(treeUri) != null ? 1 : 0;
    if (removed > 0) _storageGrantsCtrl.add(_sortedStorageGrants());
    return removed;
  }

  // --- Background Tasks ---
  @override
  Future<void> upsertBackgroundTask(BackgroundTasksCompanion entry) async {
    final id = entry.id.value;
    final existing = _backgroundTasks[id];
    _backgroundTasks[id] = BackgroundTask(
      id: id,
      type: entry.type.present ? entry.type.value : (existing?.type ?? ''),
      title: entry.title.present ? entry.title.value : (existing?.title ?? ''),
      inputUri: entry.inputUri.present
          ? entry.inputUri.value
          : (existing?.inputUri ?? ''),
      status: entry.status.present
          ? entry.status.value
          : (existing?.status ?? 'queued'),
      progress: entry.progress.present
          ? entry.progress.value
          : (existing?.progress ?? 0.0),
      bytesProcessed: entry.bytesProcessed.present
          ? entry.bytesProcessed.value
          : (existing?.bytesProcessed ?? 0),
      totalBytes: entry.totalBytes.present
          ? entry.totalBytes.value
          : (existing?.totalBytes ?? 0),
      speedBytesPerSec: entry.speedBytesPerSec.present
          ? entry.speedBytesPerSec.value
          : (existing?.speedBytesPerSec ?? 0),
      etaMs: entry.etaMs.present ? entry.etaMs.value : (existing?.etaMs ?? 0),
      outputPath: entry.outputPath.present
          ? entry.outputPath.value
          : (existing?.outputPath ?? ''),
      outputUri: entry.outputUri.present
          ? entry.outputUri.value
          : (existing?.outputUri ?? ''),
      errorMessage: entry.errorMessage.present
          ? entry.errorMessage.value
          : existing?.errorMessage,
      canRetry: entry.canRetry.present
          ? entry.canRetry.value
          : (existing?.canRetry ?? false),
      canPause: entry.canPause.present
          ? entry.canPause.value
          : (existing?.canPause ?? false),
      metadataJson: entry.metadataJson.present
          ? entry.metadataJson.value
          : (existing?.metadataJson ?? '{}'),
      startedAt: entry.startedAt.present
          ? entry.startedAt.value
          : (existing?.startedAt ?? 0),
      updatedAt: entry.updatedAt.present
          ? entry.updatedAt.value
          : (existing?.updatedAt ?? 0),
    );
    _backgroundTasksCtrl.add(_sortedBackgroundTasks());
  }

  @override
  Future<BackgroundTask?> getBackgroundTask(String id) async =>
      _backgroundTasks[id];

  @override
  Future<List<BackgroundTask>> getAllBackgroundTasks() async =>
      _sortedBackgroundTasks();

  @override
  Stream<List<BackgroundTask>> watchBackgroundTasks() =>
      _withInitial(_sortedBackgroundTasks, _backgroundTasksCtrl.stream);

  @override
  Future<int> deleteBackgroundTask(String id) async {
    final removed = _backgroundTasks.remove(id) != null ? 1 : 0;
    if (removed > 0) _backgroundTasksCtrl.add(_sortedBackgroundTasks());
    return removed;
  }

  @override
  Future<int> deleteTerminalBackgroundTasks() async {
    final before = _backgroundTasks.length;
    _backgroundTasks.removeWhere(
      (_, task) =>
          task.status == 'completed' ||
          task.status == 'failed' ||
          task.status == 'cancelled',
    );
    final removed = before - _backgroundTasks.length;
    if (removed > 0) _backgroundTasksCtrl.add(_sortedBackgroundTasks());
    return removed;
  }

  // --- Media Transcripts ---
  @override
  Future<void> upsertMediaTranscript(MediaTranscriptsCompanion entry) async {
    final id = entry.id.value;
    final existing = _mediaTranscripts[id];
    _mediaTranscripts[id] = MediaTranscript(
      id: id,
      contentUri: entry.contentUri.present
          ? entry.contentUri.value
          : (existing?.contentUri ?? ''),
      mediaTitle: entry.mediaTitle.present
          ? entry.mediaTitle.value
          : (existing?.mediaTitle ?? ''),
      languageMode: entry.languageMode.present
          ? entry.languageMode.value
          : (existing?.languageMode ?? 'en'),
      modelId: entry.modelId.present
          ? entry.modelId.value
          : (existing?.modelId ?? 'base-q5_1'),
      fullText: entry.fullText.present
          ? entry.fullText.value
          : (existing?.fullText ?? ''),
      segmentsJson: entry.segmentsJson.present
          ? entry.segmentsJson.value
          : (existing?.segmentsJson ?? '[]'),
      durationMs: entry.durationMs.present
          ? entry.durationMs.value
          : (existing?.durationMs ?? 0),
      createdAt: entry.createdAt.present
          ? entry.createdAt.value
          : (existing?.createdAt ?? 0),
      updatedAt: entry.updatedAt.present
          ? entry.updatedAt.value
          : (existing?.updatedAt ?? 0),
    );
    _mediaTranscriptsCtrl.add(_sortedMediaTranscripts());
  }

  @override
  Future<MediaTranscript?> getMediaTranscript(String id) async =>
      _mediaTranscripts[id];

  @override
  Future<List<MediaTranscript>> getTranscriptsByUri(String contentUri) async =>
      _sortedMediaTranscripts(contentUri: contentUri);

  @override
  Stream<List<MediaTranscript>> watchAllTranscripts() =>
      _withInitial(_sortedMediaTranscripts, _mediaTranscriptsCtrl.stream);

  @override
  Stream<List<MediaTranscript>> watchTranscriptsForUri(String contentUri) =>
      _withInitial(
        () => _sortedMediaTranscripts(contentUri: contentUri),
        _mediaTranscriptsCtrl.stream
            .map((_) => _sortedMediaTranscripts(contentUri: contentUri)),
      );

  @override
  Future<int> deleteMediaTranscript(String id) async {
    final removed = _mediaTranscripts.remove(id) != null ? 1 : 0;
    if (removed > 0) _mediaTranscriptsCtrl.add(_sortedMediaTranscripts());
    return removed;
  }

  // --- File Operations Metadata Maintenance ---
  bool _migrateSingleVideoUriMutable({
    required String oldUri,
    required String newUri,
    String? newTitle,
    String? newFolderName,
    required Set<String> dirtyStreams,
  }) {
    if (oldUri.isEmpty || newUri.isEmpty) return false;
    final cleanTitle = newTitle?.trim();
    final hasNewTitle = cleanTitle != null && cleanTitle.isNotEmpty;

    if (oldUri == newUri) {
      if (!hasNewTitle && newFolderName == null) return false;
      var changed = false;
      final hist = _history[oldUri];
      if (hist != null) {
        _history[oldUri] = hist.copyWith(
          title: hasNewTitle ? cleanTitle : hist.title,
          folderName: newFolderName ?? hist.folderName,
        );
        dirtyStreams.add('history');
        changed = true;
      }
      if (hasNewTitle) {
        final vault = _vault[oldUri];
        if (vault != null) {
          _vault[oldUri] = vault.copyWith(title: cleanTitle);
          dirtyStreams.add('vault');
          changed = true;
        }
      }
      return changed;
    }

    var changed = false;
    final hist = _history.remove(oldUri);
    if (hist != null) {
      _history[newUri] = hist.copyWith(
        contentUri: newUri,
        title: hasNewTitle ? cleanTitle : hist.title,
        folderName: newFolderName ?? hist.folderName,
      );
      dirtyStreams.add('history');
      changed = true;
    }

    for (final entry in _bookmarks.entries.toList()) {
      if (entry.value.contentUri == oldUri) {
        _bookmarks[entry.key] = entry.value.copyWith(contentUri: newUri);
        dirtyStreams.add('bookmarks');
        changed = true;
      }
    }

    final vault = _vault.remove(oldUri);
    if (vault != null) {
      _vault[newUri] = vault.copyWith(
        contentUri: newUri,
        title: hasNewTitle ? cleanTitle : vault.title,
      );
      dirtyStreams.add('vault');
      changed = true;
    }

    if (_favorites.remove(oldUri)) {
      _favorites.add(newUri);
      dirtyStreams.add('favorites');
      changed = true;
    }

    final existingKeys = _playlistItems.values
        .where((i) => i.contentUri == newUri)
        .map((i) => i.playlistId)
        .toSet();
    final affectedPlaylists = <int>{};
    var changedItems = false;
    for (final entry in _playlistItems.entries.toList()) {
      if (entry.value.contentUri == oldUri) {
        affectedPlaylists.add(entry.value.playlistId);
        if (existingKeys.contains(entry.value.playlistId)) {
          _playlistItems.remove(entry.key);
        } else {
          _playlistItems[entry.key] = entry.value.copyWith(contentUri: newUri);
          existingKeys.add(entry.value.playlistId);
        }
        changedItems = true;
      }
    }
    if (changedItems) {
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final pid in affectedPlaylists) {
        if (_playlists.containsKey(pid)) {
          _playlists[pid] = _playlists[pid]!.copyWith(updatedAt: now);
        }
      }
      dirtyStreams.add('playlistItems');
      dirtyStreams.add('playlists');
      changed = true;
    }
    return changed;
  }

  void _emitDirtyStreams(Set<String> dirtyStreams) {
    if (dirtyStreams.contains('history')) _historyCtrl.add(_sortedHistory());
    if (dirtyStreams.contains('folders')) {
      _foldersCtrl.add(_folders.values.toList());
    }
    if (dirtyStreams.contains('audioFolders')) {
      _audioFoldersCtrl.add(_sortedAudioFolders());
    }
    if (dirtyStreams.contains('bookmarks')) {
      _bookmarksCtrl.add(_bookmarks.values.toList());
    }
    if (dirtyStreams.contains('vault')) _vaultCtrl.add(_sortedVault());
    if (dirtyStreams.contains('favorites')) {
      _favoritesCtrl.add(Set<String>.of(_favorites));
    }
    if (dirtyStreams.contains('playlistItems')) {
      _playlistItemsCtrl.add(_sortedPlaylistItems());
    }
    if (dirtyStreams.contains('playlists')) {
      _playlistsCtrl.add(_sortedPlaylists());
    }
  }

  @override
  Future<void> migrateVideoUri(
    String oldUri,
    String newUri, {
    String? newTitle,
    String? newFolderName,
  }) async {
    final dirty = <String>{};
    _migrateSingleVideoUriMutable(
      oldUri: oldUri,
      newUri: newUri,
      newTitle: newTitle,
      newFolderName: newFolderName,
      dirtyStreams: dirty,
    );
    _emitDirtyStreams(dirty);
  }

  @override
  Future<void> migrateVideoUrisBatch(
    List<
        ({
          String oldUri,
          String newUri,
          String? newTitle,
          String? newFolderName,
        })> migrations,
  ) async {
    if (migrations.isEmpty) return;
    final dirty = <String>{};
    for (final item in migrations) {
      _migrateSingleVideoUriMutable(
        oldUri: item.oldUri,
        newUri: item.newUri,
        newTitle: item.newTitle,
        newFolderName: item.newFolderName,
        dirtyStreams: dirty,
      );
    }
    _emitDirtyStreams(dirty);
  }

  @override
  Future<void> migrateFolderPath({
    required String oldFolderId,
    required String newFolderId,
    required String newFolderName,
    String? oldFolderPath,
    String? newFolderPath,
    Map<String, String> movedUriMap = const {},
    Map<String, String> renamedTitles = const {},
  }) async {
    if (oldFolderId.isEmpty || newFolderId.isEmpty) return;
    final cleanFolderName =
        newFolderName.trim().isEmpty ? newFolderId : newFolderName.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    final dirty = <String>{};

    final oldCfg = _folders[oldFolderId];
    if (oldCfg != null) {
      if (oldFolderId != newFolderId) {
        _folders.remove(oldFolderId);
      }
      _folders[newFolderId] = FolderConfig(
        folderId: newFolderId,
        folderName: cleanFolderName,
        isExcluded: oldCfg.isExcluded,
        customSkipIntroSec: oldCfg.customSkipIntroSec,
      );
      dirty.add('folders');
    }

    final oldAudioCfg = _audioFolders[oldFolderId];
    if (oldAudioCfg != null) {
      if (oldFolderId != newFolderId) {
        _audioFolders.remove(oldFolderId);
      }
      _audioFolders[newFolderId] = AudioFolderConfig(
        folderId: newFolderId,
        folderName: cleanFolderName,
        folderPath: newFolderPath ?? oldAudioCfg.folderPath,
        isIncluded: oldAudioCfg.isIncluded,
        isExcluded: oldAudioCfg.isExcluded,
        updatedAt: now,
      );
      dirty.add('audioFolders');
    }

    for (final entry in movedUriMap.entries) {
      _migrateSingleVideoUriMutable(
        oldUri: entry.key,
        newUri: entry.value,
        newTitle: renamedTitles[entry.key],
        newFolderName: cleanFolderName,
        dirtyStreams: dirty,
      );
    }
    _emitDirtyStreams(dirty);
  }

  @override
  Future<void> deleteVideoMetadata(String contentUri) async {
    if (contentUri.isEmpty) return;
    if (_history.remove(contentUri) != null) {
      _historyCtrl.add(_sortedHistory());
    }
    final prevLen = _bookmarks.length;
    _bookmarks.removeWhere((_, b) => b.contentUri == contentUri);
    if (_bookmarks.length != prevLen) {
      _bookmarksCtrl.add(_bookmarks.values.toList());
    }
    if (_vault.remove(contentUri) != null) {
      _vaultCtrl.add(_sortedVault());
    }
    if (_favorites.remove(contentUri)) {
      _favoritesCtrl.add(Set<String>.of(_favorites));
    }
    final affectedPlaylists = _playlistItems.values
        .where((i) => i.contentUri == contentUri)
        .map((i) => i.playlistId)
        .toSet();
    final prevItems = _playlistItems.length;
    _playlistItems.removeWhere((_, i) => i.contentUri == contentUri);
    if (_playlistItems.length != prevItems) {
      final now = DateTime.now().millisecondsSinceEpoch;
      var updatedPlaylists = false;
      for (final pid in affectedPlaylists) {
        if (_playlists.containsKey(pid)) {
          _playlists[pid] = _playlists[pid]!.copyWith(updatedAt: now);
          updatedPlaylists = true;
        }
      }
      _playlistItemsCtrl.add(_sortedPlaylistItems());
      if (updatedPlaylists) {
        _playlistsCtrl.add(_sortedPlaylists());
      }
    }
  }

  @override
  Future<void> close() async {
    await _historyCtrl.close();
    await _foldersCtrl.close();
    await _audioFoldersCtrl.close();
    await _btCtrl.close();
    await _bookmarksCtrl.close();
    await _vaultCtrl.close();
    await _favoritesCtrl.close();
    await _playlistsCtrl.close();
    await _playlistItemsCtrl.close();
    await _recycleBinCtrl.close();
    await _storageGrantsCtrl.close();
    await _backgroundTasksCtrl.close();
    await _mediaTranscriptsCtrl.close();
  }
}
