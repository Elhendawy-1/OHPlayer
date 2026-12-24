import 'dart:async';

import 'oh_data_store.dart';
import 'oh_database.dart';

/// Pure-Dart in-memory [OHDataStore] used for Web visual QA previews
/// where native SQLite FFI is unavailable.
class InMemoryOHStore implements OHDataStore {
  final Map<String, VideoHistory> _history = {};
  final Map<String, FolderConfig> _folders = {};
  final Map<String, BluetoothDelay> _btDelays = {};
  final Map<int, VideoBookmark> _bookmarks = {};
  final Map<String, VaultEntry> _vault = {};
  final Set<String> _favorites = {};
  final Map<int, Playlist> _playlists = {};
  final Map<int, PlaylistItem> _playlistItems = {};
  int _nextBookmarkId = 1;
  int _nextPlaylistId = 1;
  int _nextPlaylistItemId = 1;

  final _historyCtrl = StreamController<List<VideoHistory>>.broadcast();
  final _foldersCtrl = StreamController<List<FolderConfig>>.broadcast();
  final _btCtrl = StreamController<List<BluetoothDelay>>.broadcast();
  final _bookmarksCtrl = StreamController<List<VideoBookmark>>.broadcast();
  final _vaultCtrl = StreamController<List<VaultEntry>>.broadcast();
  final _favoritesCtrl = StreamController<Set<String>>.broadcast();
  final _playlistsCtrl = StreamController<List<Playlist>>.broadcast();
  final _playlistItemsCtrl = StreamController<List<PlaylistItem>>.broadcast();

  Stream<T> _withInitial<T>(T Function() snapshot, Stream<T> updates) async* {
    yield snapshot();
    yield* updates;
  }

  List<VideoHistory> _sortedHistory() {
    final list = _history.values.toList()
      ..sort((a, b) => b.lastPlayedAt.compareTo(a.lastPlayedAt));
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

  List<Playlist> _sortedPlaylists() {
    final list = _playlists.values.toList()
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

  // --- Video History ---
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
  Future<int> createPlaylist(String name) async {
    final clean = name.trim();
    final id = _nextPlaylistId++;
    final now = DateTime.now().millisecondsSinceEpoch;
    _playlists[id] = Playlist(
      id: id,
      name: clean.isEmpty ? 'Playlist' : clean,
      createdAt: now,
      updatedAt: now,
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

  // --- File Operations Metadata Maintenance ---
  @override
  Future<void> migrateVideoUri(String oldUri, String newUri) async {
    if (oldUri == newUri || oldUri.isEmpty || newUri.isEmpty) return;
    final hist = _history.remove(oldUri);
    if (hist != null) {
      _history[newUri] = hist.copyWith(contentUri: newUri);
      _historyCtrl.add(_sortedHistory());
    }
    var changedBookmarks = false;
    for (final entry in _bookmarks.entries.toList()) {
      if (entry.value.contentUri == oldUri) {
        _bookmarks[entry.key] = entry.value.copyWith(contentUri: newUri);
        changedBookmarks = true;
      }
    }
    if (changedBookmarks) _bookmarksCtrl.add(_bookmarks.values.toList());

    final vault = _vault.remove(oldUri);
    if (vault != null) {
      _vault[newUri] = vault.copyWith(contentUri: newUri);
      _vaultCtrl.add(_sortedVault());
    }

    if (_favorites.remove(oldUri)) {
      _favorites.add(newUri);
      _favoritesCtrl.add(Set<String>.of(_favorites));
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
      _playlistItemsCtrl.add(_sortedPlaylistItems());
      _playlistsCtrl.add(_sortedPlaylists());
    }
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
    final prevItems = _playlistItems.length;
    _playlistItems.removeWhere((_, i) => i.contentUri == contentUri);
    if (_playlistItems.length != prevItems) {
      _playlistItemsCtrl.add(_sortedPlaylistItems());
    }
  }

  @override
  Future<void> close() async {
    await _historyCtrl.close();
    await _foldersCtrl.close();
    await _btCtrl.close();
    await _bookmarksCtrl.close();
    await _vaultCtrl.close();
    await _favoritesCtrl.close();
    await _playlistsCtrl.close();
    await _playlistItemsCtrl.close();
  }
}
