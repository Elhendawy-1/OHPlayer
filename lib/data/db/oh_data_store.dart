import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'in_memory_oh_store.dart';
import 'oh_database.dart';

final dataStoreProvider = Provider<OHDataStore>((ref) {
  final store = kIsWeb ? InMemoryOHStore() : OHDatabase();
  ref.onDispose(store.close);
  return store;
});

abstract class OHDataStore {
  // Video History
  Future<void> upsertHistory(VideoHistoriesCompanion entry);
  Future<VideoHistory?> getHistory(String contentUri);
  Stream<List<VideoHistory>> watchAllHistory();
  Future<int> deleteHistoryByUri(String contentUri);
  Future<int> clearHistory();

  // Folder Config
  Future<void> upsertFolderConfig(FolderConfigsCompanion entry);
  Stream<List<FolderConfig>> watchFolderConfigs();
  Future<FolderConfig?> getFolderConfig(String folderId);
  Future<int> setFolderExcluded(String folderId, bool excluded);
  Future<int> updateFolderSkipIntro(String folderId, int? skipIntroSec);
  Future<int> deleteFolderConfig(String folderId);

  // Bluetooth A/V Delay
  Future<int> getBluetoothDelay(String deviceName);
  Future<void> setBluetoothDelay(String deviceName, int delayMs);
  Stream<List<BluetoothDelay>> watchBluetoothDelays();

  // Custom Named Bookmarks
  Future<int> addBookmark({
    required String contentUri,
    required int positionMs,
    required String label,
    int? createdAtMs,
  });
  Future<int> renameBookmark(int id, String newLabel);
  Future<int> deleteBookmark(int id);
  Future<List<VideoBookmark>> getBookmarksByUri(String contentUri);
  Stream<List<VideoBookmark>> watchBookmarksForVideo(String contentUri);

  // Private Vault
  Future<void> addVaultEntry(VaultEntriesCompanion entry);
  Future<int> removeVaultEntry(String contentUri);
  Future<List<VaultEntry>> getAllVaultEntries();
  Stream<List<VaultEntry>> watchVaultEntries();

  // Favorites
  Future<bool> toggleFavorite(String contentUri);
  Stream<Set<String>> watchFavoriteUris();

  // Playlists
  Future<int> createPlaylist(String name);
  Future<int> renamePlaylist(int playlistId, String newName);
  Future<int> deletePlaylist(int playlistId);
  Stream<List<Playlist>> watchPlaylists();
  Stream<List<PlaylistItem>> watchAllPlaylistItems();
  Future<int> addVideosToPlaylist(int playlistId, List<String> contentUris);
  Future<int> removeVideoFromPlaylist(int playlistId, String contentUri);
  Future<void> reorderPlaylistItem(
    int playlistId,
    int oldIndex,
    int newIndex,
  );

  // File Operations Metadata Maintenance
  Future<void> migrateVideoUri(String oldUri, String newUri);
  Future<void> deleteVideoMetadata(String contentUri);

  Future<void> close();
}
