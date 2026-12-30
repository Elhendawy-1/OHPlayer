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
  TextColumn get mediaType => text().withDefault(const Constant('video'))();
  TextColumn get folderName => text().withDefault(const Constant(''))();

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
  TextColumn get mediaType => text().withDefault(const Constant('video'))();
}

class PlaylistItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get playlistId => integer()();
  TextColumn get contentUri => text()();
  IntColumn get position => integer()();
  IntColumn get addedAt => integer()();
}

class RecycleBinItems extends Table {
  TextColumn get id => text()();
  TextColumn get originalUri => text()();
  TextColumn get originalPath => text()();
  TextColumn get originalParentPath => text()();
  TextColumn get originalFolderName => text()();
  TextColumn get displayName => text()();
  TextColumn get itemType => text()();
  TextColumn get mimeType => text().withDefault(const Constant(''))();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  TextColumn get storageVolumeId => text().withDefault(const Constant(''))();
  TextColumn get storageTreeUri => text().nullable()();
  TextColumn get stagedPath => text()();
  TextColumn get childManifestJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get metadataSnapshotJson =>
      text().withDefault(const Constant('{}'))();
  IntColumn get deletedAt => integer()();
  IntColumn get expiresAt => integer()();
  TextColumn get trashMode => text().withDefault(const Constant('app_staged'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ExternalStorageGrants extends Table {
  TextColumn get treeUri => text()();
  TextColumn get volumeUuid => text().withDefault(const Constant(''))();
  TextColumn get displayName => text()();
  TextColumn get storageType => text().withDefault(const Constant('external'))();
  IntColumn get totalBytes => integer().withDefault(const Constant(0))();
  IntColumn get availableBytes => integer().withDefault(const Constant(0))();
  IntColumn get lastConnectedAt => integer()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {treeUri};
}

class AudioFolderConfigs extends Table {
  TextColumn get folderId => text()();
  TextColumn get folderName => text()();
  TextColumn get folderPath => text().withDefault(const Constant(''))();
  BoolColumn get isIncluded => boolean().withDefault(const Constant(true))();
  BoolColumn get isExcluded => boolean().withDefault(const Constant(false))();
  RealColumn get customSpeed => real().nullable()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {folderId};
}

class BackgroundTasks extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  TextColumn get title => text()();
  TextColumn get inputUri => text()();
  TextColumn get status => text()();
  RealColumn get progress => real().withDefault(const Constant(0.0))();
  IntColumn get bytesProcessed => integer().withDefault(const Constant(0))();
  IntColumn get totalBytes => integer().withDefault(const Constant(0))();
  IntColumn get speedBytesPerSec => integer().withDefault(const Constant(0))();
  IntColumn get etaMs => integer().withDefault(const Constant(0))();
  TextColumn get outputPath => text().withDefault(const Constant(''))();
  TextColumn get outputUri => text().withDefault(const Constant(''))();
  TextColumn get errorMessage => text().nullable()();
  BoolColumn get canRetry => boolean().withDefault(const Constant(false))();
  BoolColumn get canPause => boolean().withDefault(const Constant(false))();
  TextColumn get metadataJson => text().withDefault(const Constant('{}'))();
  IntColumn get startedAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class MediaTranscripts extends Table {
  TextColumn get id => text()();
  TextColumn get contentUri => text()();
  TextColumn get mediaTitle => text()();
  TextColumn get languageMode => text()();
  TextColumn get modelId => text()();
  TextColumn get fullText => text()();
  TextColumn get segmentsJson => text().withDefault(const Constant('[]'))();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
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
    RecycleBinItems,
    ExternalStorageGrants,
    AudioFolderConfigs,
    BackgroundTasks,
    MediaTranscripts,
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
  int get schemaVersion => 5;

  Future<bool> _hasColumn(String tableName, String columnName) async {
    final rows = await customSelect('PRAGMA table_info("$tableName")').get();
    return rows.any((row) => row.read<String>('name') == columnName);
  }

  Future<void> _addColumnIfMissing(
    Migrator m,
    TableInfo<Table, dynamic> table,
    GeneratedColumn<Object> column,
  ) async {
    if (!await _hasColumn(table.actualTableName, column.name)) {
      await m.addColumn(table, column);
    }
  }

  Future<void> _deduplicatePlaylistItems() async {
    await customStatement(
      'DELETE FROM playlist_items '
      'WHERE id NOT IN ('
      '  SELECT MIN(id) FROM playlist_items GROUP BY playlist_id, content_uri'
      ')',
    );
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(favoriteVideos);
            await m.createTable(playlists);
            await m.createTable(playlistItems);
          }
          if (from < 3) {
            await m.createTable(recycleBinItems);
            await m.createTable(externalStorageGrants);
            await m.createTable(audioFolderConfigs);
            await _addColumnIfMissing(m, playlists, playlists.mediaType);
            await _addColumnIfMissing(
              m,
              videoHistories,
              videoHistories.mediaType,
            );
            await _addColumnIfMissing(
              m,
              videoHistories,
              videoHistories.folderName,
            );
            await _deduplicatePlaylistItems();
            await customStatement(
              'CREATE UNIQUE INDEX IF NOT EXISTS idx_playlist_items_unique '
              'ON playlist_items (playlist_id, content_uri)',
            );
          }
          if (from < 4) {
            await m.createTable(backgroundTasks);
            await m.createTable(mediaTranscripts);
            await _addColumnIfMissing(
              m,
              recycleBinItems,
              recycleBinItems.trashMode,
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_background_tasks_status_updated '
              'ON background_tasks (status, updated_at)',
            );
            await customStatement(
              'CREATE INDEX IF NOT EXISTS idx_media_transcripts_uri_created '
              'ON media_transcripts (content_uri, created_at)',
            );
          }
          if (from < 5) {
            await _addColumnIfMissing(
              m,
              audioFolderConfigs,
              audioFolderConfigs.customSpeed,
            );
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA busy_timeout = 5000;');
          try {
            await customStatement('PRAGMA journal_mode = WAL;');
          } catch (_) {
            // In-memory or restricted SQLite environments may reject WAL.
          }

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
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_playlist_items_unique '
            'ON playlist_items (playlist_id, content_uri)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_video_histories_last_played '
            'ON video_histories (last_played_at)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_recycle_bin_expires_at '
            'ON recycle_bin_items (expires_at)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_recycle_bin_deleted_at '
            'ON recycle_bin_items (deleted_at)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_recycle_bin_item_type '
            'ON recycle_bin_items (item_type)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_background_tasks_status_updated '
            'ON background_tasks (status, updated_at)',
          );
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_media_transcripts_uri_created '
            'ON media_transcripts (content_uri, created_at)',
          );
        },
      );

  static QueryExecutor _openConnection() {
    return driftDatabase(name: 'oh_player');
  }
}
