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
  // Video & Audio Media History
  Future<void> upsertHistory(VideoHistoriesCompanion entry);
  Future<VideoHistory?> getHistory(String contentUri);
  Stream<List<VideoHistory>> watchAllHistory();
  Stream<List<VideoHistory>> watchRecentMediaHistory({
    int limit = 20,
    String? mediaType,
  });
  Future<List<VideoHistory>> getRecentMediaHistory({
    int limit = 20,
    String? mediaType,
  });
  Future<int> deleteHistoryByUri(String contentUri);
  Future<int> clearHistory();

  // Folder Config
  Future<void> upsertFolderConfig(FolderConfigsCompanion entry);
  Stream<List<FolderConfig>> watchFolderConfigs();
  Future<FolderConfig?> getFolderConfig(String folderId);
  Future<int> setFolderExcluded(String folderId, bool excluded);
  Future<int> updateFolderSkipIntro(String folderId, int? skipIntroSec);
  Future<int> deleteFolderConfig(String folderId);

  // Audio Folder Config
  Future<void> upsertAudioFolderConfig(AudioFolderConfigsCompanion entry);
  Future<AudioFolderConfig?> getAudioFolderConfig(String folderId);
  Future<List<AudioFolderConfig>> getAllAudioFolderConfigs();
  Stream<List<AudioFolderConfig>> watchAudioFolderConfigs();
  Future<int> setAudioFolderFilter(
    String folderId, {
    required String folderName,
    String folderPath = '',
    required bool isIncluded,
    required bool isExcluded,
  });
  Future<int> deleteAudioFolderConfig(String folderId);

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
  Stream<List<VideoBookmark>> watchAllBookmarks();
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

  // Playlists (Video & Audio)
  Future<int> createPlaylist(String name, {String mediaType = 'video'});
  Future<int> renamePlaylist(int playlistId, String newName);
  Future<int> deletePlaylist(int playlistId);
  Stream<List<Playlist>> watchPlaylists();
  Future<List<Playlist>> getPlaylistsByMediaType(String mediaType);
  Stream<List<Playlist>> watchPlaylistsByMediaType(String mediaType);
  Stream<List<PlaylistItem>> watchAllPlaylistItems();
  Future<int> addVideosToPlaylist(int playlistId, List<String> contentUris);
  Future<int> removeVideoFromPlaylist(int playlistId, String contentUri);
  Future<void> reorderPlaylistItem(
    int playlistId,
    int oldIndex,
    int newIndex,
  );

  // Recycle Bin
  Future<void> upsertRecycleBinItem(RecycleBinItemsCompanion entry);
  Future<void> upsertRecycleBinItems(List<RecycleBinItemsCompanion> entries);
  Future<RecycleBinItem?> getRecycleBinItem(String id);
  Future<List<RecycleBinItem>> getAllRecycleBinItems();
  Stream<List<RecycleBinItem>> watchRecycleBinItems();
  Future<List<RecycleBinItem>> getExpiredRecycleBinItems(int nowMs);
  Future<int> deleteRecycleBinItem(String id);
  Future<int> deleteRecycleBinItems(List<String> ids);
  Future<int> clearRecycleBin();

  // External Storage Grants (SAF)
  Future<void> upsertExternalStorageGrant(ExternalStorageGrantsCompanion entry);
  Future<ExternalStorageGrant?> getExternalStorageGrant(String treeUri);
  Future<List<ExternalStorageGrant>> getAllExternalStorageGrants();
  Stream<List<ExternalStorageGrant>> watchExternalStorageGrants();
  Future<int> updateExternalStorageGrantStats(
    String treeUri, {
    required int totalBytes,
    required int availableBytes,
    required int lastConnectedAt,
  });
  Future<int> deleteExternalStorageGrant(String treeUri);

  // Background Tasks
  Future<void> upsertBackgroundTask(BackgroundTasksCompanion entry);
  Future<BackgroundTask?> getBackgroundTask(String id);
  Future<List<BackgroundTask>> getAllBackgroundTasks();
  Stream<List<BackgroundTask>> watchBackgroundTasks();
  Future<int> deleteBackgroundTask(String id);
  Future<int> deleteTerminalBackgroundTasks();

  // Media Transcripts
  Future<void> upsertMediaTranscript(MediaTranscriptsCompanion entry);
  Future<MediaTranscript?> getMediaTranscript(String id);
  Future<List<MediaTranscript>> getTranscriptsByUri(String contentUri);
  Stream<List<MediaTranscript>> watchAllTranscripts();
  Stream<List<MediaTranscript>> watchTranscriptsForUri(String contentUri);
  Future<int> deleteMediaTranscript(String id);

  // File Operations Metadata Maintenance
  Future<void> migrateVideoUri(
    String oldUri,
    String newUri, {
    String? newTitle,
    String? newFolderName,
  });
  Future<void> migrateVideoUrisBatch(
    List<
        ({
          String oldUri,
          String newUri,
          String? newTitle,
          String? newFolderName,
        })> migrations,
  );
  Future<void> migrateFolderPath({
    required String oldFolderId,
    required String newFolderId,
    required String newFolderName,
    String? oldFolderPath,
    String? newFolderPath,
    Map<String, String> movedUriMap = const {},
    Map<String, String> renamedTitles = const {},
  });
  Future<void> deleteVideoMetadata(String contentUri);

  Future<void> close();
}
