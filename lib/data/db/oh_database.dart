import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'oh_data_store.dart';

part 'oh_database.g.dart';
part 'oh_database_history.dart';
part 'oh_database_library.dart';
part 'oh_database_vault.dart';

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
class OHDatabase extends _$OHDatabase
    with
        _OHDatabaseHistoryMixin,
        _OHDatabaseLibraryMixin,
        _OHDatabaseVaultMixin
    implements OHDataStore {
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
        beforeOpen: (details) async {
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_video_bookmarks_uri '
            'ON video_bookmarks (content_uri)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_playlist_items_playlist '
            'ON playlist_items (playlist_id)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_playlist_items_uri '
            'ON playlist_items (content_uri)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_video_histories_last_played '
            'ON video_histories (last_played_at)',
          );
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'oh_player');
  }
}
