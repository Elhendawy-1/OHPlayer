import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:path/path.dart' as p;

class _RawLegacyV4SeederDb extends GeneratedDatabase {
  _RawLegacyV4SeederDb(super.e, {required this.onSeed});

  final Future<void> Function(_RawLegacyV4SeederDb db) onSeed;

  @override
  int get schemaVersion => 4;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (_) async => onSeed(this),
      );
}

Future<void> _seedV4DatabaseOnDisk(File dbFile) async {
  final seeder = _RawLegacyV4SeederDb(
    NativeDatabase(dbFile),
    onSeed: (db) async {
      await db.customStatement('''
        CREATE TABLE video_histories (
          content_uri TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          last_position_ms INTEGER NOT NULL,
          duration_ms INTEGER NOT NULL,
          saved_speed REAL NOT NULL DEFAULT 1.0,
          audio_track_id TEXT NULL,
          subtitle_track_id TEXT NULL,
          subtitle_delay_ms INTEGER NOT NULL DEFAULT 0,
          last_played_at INTEGER NOT NULL,
          is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
          media_type TEXT NOT NULL DEFAULT 'video',
          folder_name TEXT NOT NULL DEFAULT ''
        );
      ''');
      await db.customStatement('''
        CREATE TABLE folder_configs (
          folder_id TEXT NOT NULL PRIMARY KEY,
          folder_name TEXT NOT NULL,
          is_excluded INTEGER NOT NULL DEFAULT 0 CHECK (is_excluded IN (0, 1)),
          custom_skip_intro_sec INTEGER NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE bluetooth_delays (
          device_name TEXT NOT NULL PRIMARY KEY,
          delay_ms INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE video_bookmarks (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          content_uri TEXT NOT NULL,
          position_ms INTEGER NOT NULL,
          label TEXT NOT NULL,
          created_at INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE vault_entries (
          content_uri TEXT NOT NULL PRIMARY KEY,
          title TEXT NOT NULL,
          duration_ms INTEGER NOT NULL,
          added_at INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE favorite_videos (
          content_uri TEXT NOT NULL PRIMARY KEY,
          added_at INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE playlists (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          media_type TEXT NOT NULL DEFAULT 'video'
        );
      ''');
      await db.customStatement('''
        CREATE TABLE playlist_items (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          playlist_id INTEGER NOT NULL,
          content_uri TEXT NOT NULL,
          position INTEGER NOT NULL,
          added_at INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE recycle_bin_items (
          id TEXT NOT NULL PRIMARY KEY,
          original_uri TEXT NOT NULL,
          original_path TEXT NOT NULL,
          original_parent_path TEXT NOT NULL,
          original_folder_name TEXT NOT NULL,
          display_name TEXT NOT NULL,
          item_type TEXT NOT NULL,
          mime_type TEXT NOT NULL DEFAULT '',
          size_bytes INTEGER NOT NULL DEFAULT 0,
          duration_ms INTEGER NOT NULL DEFAULT 0,
          storage_volume_id TEXT NOT NULL DEFAULT '',
          storage_tree_uri TEXT NULL,
          staged_path TEXT NOT NULL,
          child_manifest_json TEXT NOT NULL DEFAULT '[]',
          metadata_snapshot_json TEXT NOT NULL DEFAULT '{}',
          deleted_at INTEGER NOT NULL,
          expires_at INTEGER NOT NULL,
          trash_mode TEXT NOT NULL DEFAULT 'app_staged'
        );
      ''');
      await db.customStatement('''
        CREATE TABLE external_storage_grants (
          tree_uri TEXT NOT NULL PRIMARY KEY,
          volume_uuid TEXT NOT NULL DEFAULT '',
          display_name TEXT NOT NULL,
          storage_type TEXT NOT NULL DEFAULT 'external',
          total_bytes INTEGER NOT NULL DEFAULT 0,
          available_bytes INTEGER NOT NULL DEFAULT 0,
          last_connected_at INTEGER NOT NULL,
          created_at INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE audio_folder_configs (
          folder_id TEXT NOT NULL PRIMARY KEY,
          folder_name TEXT NOT NULL,
          folder_path TEXT NOT NULL DEFAULT '',
          is_included INTEGER NOT NULL DEFAULT 1 CHECK (is_included IN (0, 1)),
          is_excluded INTEGER NOT NULL DEFAULT 0 CHECK (is_excluded IN (0, 1)),
          updated_at INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE background_tasks (
          id TEXT NOT NULL PRIMARY KEY,
          type TEXT NOT NULL,
          title TEXT NOT NULL,
          input_uri TEXT NOT NULL,
          status TEXT NOT NULL,
          progress REAL NOT NULL DEFAULT 0.0,
          bytes_processed INTEGER NOT NULL DEFAULT 0,
          total_bytes INTEGER NOT NULL DEFAULT 0,
          speed_bytes_per_sec INTEGER NOT NULL DEFAULT 0,
          eta_ms INTEGER NOT NULL DEFAULT 0,
          output_path TEXT NOT NULL DEFAULT '',
          output_uri TEXT NOT NULL DEFAULT '',
          error_message TEXT NULL,
          can_retry INTEGER NOT NULL DEFAULT 0 CHECK (can_retry IN (0, 1)),
          can_pause INTEGER NOT NULL DEFAULT 0 CHECK (can_pause IN (0, 1)),
          metadata_json TEXT NOT NULL DEFAULT '{}',
          started_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        );
      ''');
      await db.customStatement('''
        CREATE TABLE media_transcripts (
          id TEXT NOT NULL PRIMARY KEY,
          content_uri TEXT NOT NULL,
          media_title TEXT NOT NULL,
          language_mode TEXT NOT NULL,
          model_id TEXT NOT NULL,
          full_text TEXT NOT NULL,
          segments_json TEXT NOT NULL DEFAULT '[]',
          duration_ms INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        );
      ''');

      await db.customStatement('''
        INSERT INTO audio_folder_configs
          (folder_id, folder_name, folder_path, is_included, is_excluded, updated_at)
        VALUES
          ('aud_podcasts', 'Podcasts', '/storage/emulated/0/Podcasts', 1, 0, 1700000100);
      ''');
    },
  );
  await seeder.customSelect('SELECT 1').get();
  await seeder.close();
}

void _runV5StoreContractTests(
  String label,
  OHDataStore Function() createStore,
) {
  group('AudioFolderConfigs v5 speed contract ($label)', () {
    late OHDataStore store;

    setUp(() {
      store = createStore();
    });

    tearDown(() async {
      await store.close();
    });

    test('setAudioFolderSpeed creates, clamps, updates, and clears customSpeed',
        () async {
      await store.setAudioFolderSpeed(
        'aud_books',
        folderName: 'Audiobooks',
        folderPath: '/storage/emulated/0/Audiobooks',
        customSpeed: 1.75,
      );

      var cfg = await store.getAudioFolderConfig('aud_books');
      expect(cfg, isNotNull);
      expect(cfg!.folderName, 'Audiobooks');
      expect(cfg.folderPath, '/storage/emulated/0/Audiobooks');
      expect(cfg.isIncluded, isTrue);
      expect(cfg.isExcluded, isFalse);
      expect(cfg.customSpeed, 1.75);

      // Clamping lower & upper bounds (0.25 .. 3.0)
      await store.setAudioFolderSpeed(
        'aud_books',
        folderName: 'Audiobooks',
        customSpeed: 0.1,
      );
      cfg = await store.getAudioFolderConfig('aud_books');
      expect(cfg?.customSpeed, 0.25);

      await store.setAudioFolderSpeed(
        'aud_books',
        folderName: 'Audiobooks',
        customSpeed: 5.0,
      );
      cfg = await store.getAudioFolderConfig('aud_books');
      expect(cfg?.customSpeed, 3.0);

      // Clear back to null
      await store.setAudioFolderSpeed(
        'aud_books',
        folderName: 'Audiobooks',
        customSpeed: null,
      );
      cfg = await store.getAudioFolderConfig('aud_books');
      expect(cfg?.customSpeed, isNull);
    });

    test('setAudioFolderFilter preserves customSpeed', () async {
      await store.setAudioFolderSpeed(
        'aud_lectures',
        folderName: 'Lectures',
        folderPath: '/storage/emulated/0/Lectures',
        customSpeed: 1.4,
      );

      await store.setAudioFolderFilter(
        'aud_lectures',
        folderName: 'Lectures Updated',
        folderPath: '/storage/emulated/0/Lectures',
        isIncluded: false,
        isExcluded: true,
      );

      final cfg = await store.getAudioFolderConfig('aud_lectures');
      expect(cfg?.folderName, 'Lectures Updated');
      expect(cfg?.isIncluded, isFalse);
      expect(cfg?.isExcluded, isTrue);
      expect(cfg?.customSpeed, 1.4);
    });

    test('migrateFolderPath preserves customSpeed', () async {
      await store.setAudioFolderFilter(
        'aud_old',
        folderName: 'Old Podcasts',
        folderPath: '/storage/emulated/0/Old Podcasts',
        isIncluded: true,
        isExcluded: false,
      );
      await store.setAudioFolderSpeed(
        'aud_old',
        folderName: 'Old Podcasts',
        customSpeed: 1.65,
      );

      await store.migrateFolderPath(
        oldFolderId: 'aud_old',
        newFolderId: 'aud_new',
        newFolderName: 'New Podcasts',
        oldFolderPath: '/storage/emulated/0/Old Podcasts',
        newFolderPath: '/storage/emulated/0/New Podcasts',
      );

      expect(await store.getAudioFolderConfig('aud_old'), isNull);
      final migrated = await store.getAudioFolderConfig('aud_new');
      expect(migrated, isNotNull);
      expect(migrated!.folderName, 'New Podcasts');
      expect(migrated.folderPath, '/storage/emulated/0/New Podcasts');
      expect(migrated.isIncluded, isTrue);
      expect(migrated.isExcluded, isFalse);
      expect(migrated.customSpeed, 1.65);
    });
  });
}

void main() {
  group('Real SQLite Disk Migration (v4 -> v5)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('oh_db_v5_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('upgrades v4 database to v5 adding custom_speed without losing rows',
        () async {
      final dbFile = File(p.join(tempDir.path, 'legacy_v4.sqlite'));
      await _seedV4DatabaseOnDisk(dbFile);

      final db = OHDatabase(NativeDatabase(dbFile));
      addTearDown(db.close);

      expect(db.schemaVersion, 5);
      final userVersion =
          (await db.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version');
      expect(userVersion, 5);

      final columns = await db
          .customSelect('PRAGMA table_info("audio_folder_configs")')
          .get();
      final columnNames = columns.map((r) => r.read<String>('name')).toSet();
      expect(columnNames, contains('custom_speed'));
      expect(columnNames, isNot(contains('custom_pitch')));

      final existing = await db.getAudioFolderConfig('aud_podcasts');
      expect(existing, isNotNull);
      expect(existing!.folderName, 'Podcasts');
      expect(existing.isIncluded, isTrue);
      expect(existing.customSpeed, isNull);

      await db.setAudioFolderSpeed(
        'aud_podcasts',
        folderName: 'Podcasts',
        customSpeed: 1.5,
      );
      final updated = await db.getAudioFolderConfig('aud_podcasts');
      expect(updated?.customSpeed, 1.5);
    });
  });

  _runV5StoreContractTests(
    'OHDatabase (SQLite)',
    () => OHDatabase(NativeDatabase.memory()),
  );
  _runV5StoreContractTests(
    'InMemoryOHStore',
    () => InMemoryOHStore(),
  );
}
