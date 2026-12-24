import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'oh_data_store.dart';

part 'oh_database.g.dart';

class VideoHistories extends Table {
  TextColumn get contentUri => text()();
  TextColumn get title => text()();
  IntColumn get lastPositionMs => integer()();
  IntColumn get durationMs => integer()();
  RealColumn get savedSpeed => real().withDefault(const Constant(1.0))();
  TextColumn get audioTrackId => text().nullable()();
  TextColumn get subtitleTrackId => text().nullable()();
  IntColumn get subtitleDelayMs => integer().withDefault(const Constant(0))();
  IntColumn get lastPlayedAt => integer()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {contentUri};
}

class FolderConfigs extends Table {
  TextColumn get folderId => text()();
  TextColumn get folderName => text()();
  BoolColumn get isExcluded => boolean().withDefault(const Constant(false))();
  IntColumn get customSkipIntroSec => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {folderId};
}

class BluetoothDelays extends Table {
  TextColumn get deviceName => text()();
  IntColumn get delayMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {deviceName};
}

class VideoBookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get contentUri => text()();
  IntColumn get positionMs => integer()();
  TextColumn get label => text()();
  IntColumn get createdAt => integer()();
}

class VaultEntries extends Table {
  TextColumn get contentUri => text()();
  TextColumn get title => text()();
  IntColumn get durationMs => integer()();
  IntColumn get addedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {contentUri};
}

class FavoriteVideos extends Table {
  TextColumn get contentUri => text()();
  IntColumn get addedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {contentUri};
}

class Playlists extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
}

class PlaylistItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get playlistId => integer()();
  TextColumn get contentUri => text()();
  IntColumn get position => integer()();
  IntColumn get addedAt => integer()();
}

@DriftDatabase(
  tables: [
    VideoHistories,
    FolderConfigs,
    BluetoothDelays,
    VideoBookmarks,
    VaultEntries,
    FavoriteVideos,
    Playlists,
    PlaylistItems,
  ],
)
class OHDatabase extends _$OHDatabase implements OHDataStore {
  OHDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(favoriteVideos);
            await m.createTable(playlists);
            await m.createTable(playlistItems);
          }
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'oh_player');
  }

  // --- Video History ---
  @override
  Future<void> upsertHistory(VideoHistoriesCompanion entry) {
    return into(videoHistories).insertOnConflictUpdate(entry);
  }

  @override
  Future<VideoHistory?> getHistory(String contentUri) {
    return (select(videoHistories)
          ..where((t) => t.contentUri.equals(contentUri)))
        .getSingleOrNull();
  }

  @override
  Stream<List<VideoHistory>> watchAllHistory() {
    return (select(videoHistories)
          ..orderBy([(t) => OrderingTerm.desc(t.lastPlayedAt)]))
        .watch();
  }

  @override
  Future<int> deleteHistoryByUri(String contentUri) {
    return (delete(videoHistories)
          ..where((t) => t.contentUri.equals(contentUri)))
        .go();
  }

  @override
  Future<int> clearHistory() => delete(videoHistories).go();

  // --- Folder Config ---
  @override
  Future<void> upsertFolderConfig(FolderConfigsCompanion entry) {
    return into(folderConfigs).insertOnConflictUpdate(entry);
  }

  @override
  Stream<List<FolderConfig>> watchFolderConfigs() {
    return select(folderConfigs).watch();
  }

  @override
  Future<FolderConfig?> getFolderConfig(String folderId) {
    return (select(folderConfigs)
          ..where((t) => t.folderId.equals(folderId)))
        .getSingleOrNull();
  }

  @override
  Future<int> setFolderExcluded(String folderId, bool excluded) async {
    final updated = await (update(folderConfigs)
          ..where((t) => t.folderId.equals(folderId)))
        .write(FolderConfigsCompanion(isExcluded: Value(excluded)));
    if (updated > 0) return updated;
    await upsertFolderConfig(
      FolderConfigsCompanion.insert(
        folderId: folderId,
        folderName: folderId,
        isExcluded: Value(excluded),
      ),
    );
    return 1;
  }

  @override
  Future<int> updateFolderSkipIntro(String folderId, int? skipIntroSec) async {
    final updated = await (update(folderConfigs)
          ..where((t) => t.folderId.equals(folderId)))
        .write(FolderConfigsCompanion(customSkipIntroSec: Value(skipIntroSec)));
    if (updated > 0) return updated;
    await upsertFolderConfig(
      FolderConfigsCompanion.insert(
        folderId: folderId,
        folderName: folderId,
        customSkipIntroSec: Value(skipIntroSec),
      ),
    );
    return 1;
  }

  // --- Bluetooth A/V Delay ---
  @override
  Future<int> getBluetoothDelay(String deviceName) async {
    final row = await (select(bluetoothDelays)
          ..where((t) => t.deviceName.equals(deviceName)))
        .getSingleOrNull();
    return row?.delayMs ?? 0;
  }

  @override
  Future<void> setBluetoothDelay(String deviceName, int delayMs) {
    return into(bluetoothDelays).insertOnConflictUpdate(
      BluetoothDelaysCompanion.insert(
        deviceName: deviceName,
        delayMs: delayMs.clamp(-2000, 2000),
      ),
    );
  }

  @override
  Stream<List<BluetoothDelay>> watchBluetoothDelays() {
    return select(bluetoothDelays).watch();
  }

  // --- Custom Named Bookmarks ---
  @override
  Future<int> addBookmark({
    required String contentUri,
    required int positionMs,
    required String label,
    int? createdAtMs,
  }) {
    return into(videoBookmarks).insert(
      VideoBookmarksCompanion.insert(
        contentUri: contentUri,
        positionMs: positionMs,
        label: label.trim().isEmpty ? 'Marker' : label.trim(),
        createdAt: createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  @override
  Future<int> renameBookmark(int id, String newLabel) {
    final clean = newLabel.trim();
    if (clean.isEmpty) return Future.value(0);
    return (update(videoBookmarks)..where((t) => t.id.equals(id)))
        .write(VideoBookmarksCompanion(label: Value(clean)));
  }

  @override
  Future<int> deleteBookmark(int id) {
    return (delete(videoBookmarks)..where((t) => t.id.equals(id))).go();
  }

  @override
  Future<List<VideoBookmark>> getBookmarksByUri(String contentUri) {
    return (select(videoBookmarks)
          ..where((t) => t.contentUri.equals(contentUri))
          ..orderBy([(t) => OrderingTerm.asc(t.positionMs)]))
        .get();
  }

  @override
  Stream<List<VideoBookmark>> watchBookmarksForVideo(String contentUri) {
    return (select(videoBookmarks)
          ..where((t) => t.contentUri.equals(contentUri))
          ..orderBy([(t) => OrderingTerm.asc(t.positionMs)]))
        .watch();
  }

  // --- Private Vault ---
  @override
  Future<void> addVaultEntry(VaultEntriesCompanion entry) {
    return into(vaultEntries).insertOnConflictUpdate(entry);
  }

  @override
  Future<int> removeVaultEntry(String contentUri) {
    return (delete(vaultEntries)
          ..where((t) => t.contentUri.equals(contentUri)))
        .go();
  }

  @override
  Future<List<VaultEntry>> getAllVaultEntries() {
    return (select(vaultEntries)
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .get();
  }

  @override
  Stream<List<VaultEntry>> watchVaultEntries() {
    return (select(vaultEntries)
          ..orderBy([(t) => OrderingTerm.desc(t.addedAt)]))
        .watch();
  }

  // --- Favorites ---
  @override
  Future<bool> toggleFavorite(String contentUri) async {
    if (contentUri.isEmpty) return false;
    final existing = await (select(favoriteVideos)
          ..where((t) => t.contentUri.equals(contentUri)))
        .getSingleOrNull();
    if (existing != null) {
      await (delete(favoriteVideos)
            ..where((t) => t.contentUri.equals(contentUri)))
          .go();
      return false;
    }
    await into(favoriteVideos).insertOnConflictUpdate(
      FavoriteVideosCompanion.insert(
        contentUri: contentUri,
        addedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    return true;
  }

  @override
  Stream<Set<String>> watchFavoriteUris() {
    return select(favoriteVideos)
        .watch()
        .map((rows) => rows.map((r) => r.contentUri).toSet());
  }

  // --- Playlists ---
  @override
  Future<int> createPlaylist(String name) {
    final clean = name.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    return into(playlists).insert(
      PlaylistsCompanion.insert(
        name: clean.isEmpty ? 'Playlist' : clean,
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  @override
  Future<int> renamePlaylist(int playlistId, String newName) {
    final clean = newName.trim();
    if (clean.isEmpty) return Future.value(0);
    return (update(playlists)..where((t) => t.id.equals(playlistId))).write(
      PlaylistsCompanion(
        name: Value(clean),
        updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  @override
  Future<int> deletePlaylist(int playlistId) async {
    return transaction(() async {
      await (delete(playlistItems)
            ..where((t) => t.playlistId.equals(playlistId)))
          .go();
      return (delete(playlists)..where((t) => t.id.equals(playlistId))).go();
    });
  }

  @override
  Stream<List<Playlist>> watchPlaylists() {
    return (select(playlists)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  @override
  Stream<List<PlaylistItem>> watchAllPlaylistItems() {
    return (select(playlistItems)
          ..orderBy([
            (t) => OrderingTerm.asc(t.position),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .watch();
  }

  @override
  Future<int> addVideosToPlaylist(
    int playlistId,
    List<String> contentUris,
  ) async {
    if (contentUris.isEmpty) return 0;
    return transaction(() async {
      final existing = await (select(playlistItems)
            ..where((t) => t.playlistId.equals(playlistId)))
          .get();
      final existingSet = existing.map((e) => e.contentUri).toSet();
      var nextPos = existing.isEmpty
          ? 0
          : existing
                  .map((e) => e.position)
                  .reduce((a, b) => a > b ? a : b) +
              1;
      final now = DateTime.now().millisecondsSinceEpoch;
      var added = 0;
      for (final uri in contentUris) {
        if (uri.isEmpty || !existingSet.add(uri)) continue;
        await into(playlistItems).insert(
          PlaylistItemsCompanion.insert(
            playlistId: playlistId,
            contentUri: uri,
            position: nextPos++,
            addedAt: now,
          ),
        );
        added++;
      }
      if (added > 0) {
        await (update(playlists)..where((t) => t.id.equals(playlistId))).write(
          PlaylistsCompanion(updatedAt: Value(now)),
        );
      }
      return added;
    });
  }

  @override
  Future<int> removeVideoFromPlaylist(
    int playlistId,
    String contentUri,
  ) async {
    return transaction(() async {
      final removed = await (delete(playlistItems)
            ..where(
              (t) =>
                  t.playlistId.equals(playlistId) &
                  t.contentUri.equals(contentUri),
            ))
          .go();
      if (removed > 0) {
        await (update(playlists)..where((t) => t.id.equals(playlistId))).write(
          PlaylistsCompanion(
            updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
      }
      return removed;
    });
  }

  @override
  Future<void> reorderPlaylistItem(
    int playlistId,
    int oldIndex,
    int newIndex,
  ) async {
    await transaction(() async {
      final items = await (select(playlistItems)
            ..where((t) => t.playlistId.equals(playlistId))
            ..orderBy([
              (t) => OrderingTerm.asc(t.position),
              (t) => OrderingTerm.asc(t.id),
            ]))
          .get();
      if (oldIndex < 0 ||
          oldIndex >= items.length ||
          newIndex < 0 ||
          newIndex >= items.length ||
          oldIndex == newIndex) {
        return;
      }
      final mutable = List<PlaylistItem>.of(items);
      final moved = mutable.removeAt(oldIndex);
      mutable.insert(newIndex, moved);
      for (var i = 0; i < mutable.length; i++) {
        if (mutable[i].position != i) {
          await (update(playlistItems)
                ..where((t) => t.id.equals(mutable[i].id)))
              .write(PlaylistItemsCompanion(position: Value(i)));
        }
      }
      await (update(playlists)..where((t) => t.id.equals(playlistId))).write(
        PlaylistsCompanion(
          updatedAt: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
    });
  }

  // --- File Operations Metadata Maintenance ---
  @override
  Future<void> migrateVideoUri(String oldUri, String newUri) async {
    if (oldUri == newUri || oldUri.isEmpty || newUri.isEmpty) return;
    await transaction(() async {
      final hist = await getHistory(oldUri);
      if (hist != null) {
        await into(videoHistories).insertOnConflictUpdate(
          VideoHistoriesCompanion.insert(
            contentUri: newUri,
            title: hist.title,
            lastPositionMs: hist.lastPositionMs,
            durationMs: hist.durationMs,
            savedSpeed: Value(hist.savedSpeed),
            audioTrackId: Value(hist.audioTrackId),
            subtitleTrackId: Value(hist.subtitleTrackId),
            subtitleDelayMs: Value(hist.subtitleDelayMs),
            lastPlayedAt: hist.lastPlayedAt,
            isCompleted: Value(hist.isCompleted),
          ),
        );
        await deleteHistoryByUri(oldUri);
      }

      await (update(videoBookmarks)..where((t) => t.contentUri.equals(oldUri)))
          .write(VideoBookmarksCompanion(contentUri: Value(newUri)));

      final vault = await (select(vaultEntries)
            ..where((t) => t.contentUri.equals(oldUri)))
          .getSingleOrNull();
      if (vault != null) {
        await into(vaultEntries).insertOnConflictUpdate(
          VaultEntriesCompanion.insert(
            contentUri: newUri,
            title: vault.title,
            durationMs: vault.durationMs,
            addedAt: vault.addedAt,
          ),
        );
        await removeVaultEntry(oldUri);
      }

      final fav = await (select(favoriteVideos)
            ..where((t) => t.contentUri.equals(oldUri)))
          .getSingleOrNull();
      if (fav != null) {
        await into(favoriteVideos).insertOnConflictUpdate(
          FavoriteVideosCompanion.insert(
            contentUri: newUri,
            addedAt: fav.addedAt,
          ),
        );
        await (delete(favoriteVideos)
              ..where((t) => t.contentUri.equals(oldUri)))
            .go();
      }

      await (update(playlistItems)..where((t) => t.contentUri.equals(oldUri)))
          .write(PlaylistItemsCompanion(contentUri: Value(newUri)));
    });
  }

  @override
  Future<void> deleteVideoMetadata(String contentUri) async {
    if (contentUri.isEmpty) return;
    await transaction(() async {
      await deleteHistoryByUri(contentUri);
      await (delete(videoBookmarks)
            ..where((t) => t.contentUri.equals(contentUri)))
          .go();
      await removeVaultEntry(contentUri);
      await (delete(favoriteVideos)
            ..where((t) => t.contentUri.equals(contentUri)))
          .go();
      await (delete(playlistItems)
            ..where((t) => t.contentUri.equals(contentUri)))
          .go();
    });
  }
}
