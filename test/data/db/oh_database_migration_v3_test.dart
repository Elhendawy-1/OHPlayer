import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/file_reference_migrator.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:path/path.dart' as p;

/// Minimal Drift database used solely to seed real SQLite v1 or v2 database
/// files on disk before upgrading them with [OHDatabase].
class _RawLegacySeederDb extends GeneratedDatabase {
  _RawLegacySeederDb(
    super.e, {
    required this.legacyVersion,
    required this.onSeed,
  });

  final int legacyVersion;
  final Future<void> Function(_RawLegacySeederDb db) onSeed;

  @override
  int get schemaVersion => legacyVersion;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (_) async {
          await onSeed(this);
        },
      );
}

Future<void> _seedV1DatabaseOnDisk(File dbFile) async {
  final seeder = _RawLegacySeederDb(
    NativeDatabase(dbFile),
    legacyVersion: 1,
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
          is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1))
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
        INSERT INTO video_histories
          (content_uri, title, last_position_ms, duration_ms, saved_speed, subtitle_delay_ms, last_played_at, is_completed)
        VALUES
          ('file:///v1/movie.mkv', 'Legacy V1 Movie', 45000, 180000, 1.25, -200, 1700000000, 0);
      ''');
      await db.customStatement('''
        INSERT INTO folder_configs (folder_id, folder_name, is_excluded, custom_skip_intro_sec)
        VALUES ('f_anime', 'Anime', 0, 90);
      ''');
      await db.customStatement('''
        INSERT INTO bluetooth_delays (device_name, delay_ms)
        VALUES ('Galaxy Buds', 150);
      ''');
      await db.customStatement('''
        INSERT INTO video_bookmarks (content_uri, position_ms, label, created_at)
        VALUES ('file:///v1/movie.mkv', 12000, 'Intro Peak', 1700000001);
      ''');
      await db.customStatement('''
        INSERT INTO vault_entries (content_uri, title, duration_ms, added_at)
        VALUES ('file:///v1/secret.mp4', 'V1 Secret', 60000, 1700000002);
      ''');
    },
  );
  // Trigger database creation & seeding.
  await seeder.customSelect('SELECT 1').get();
  await seeder.close();
}

Future<void> _seedV2DatabaseOnDisk(File dbFile) async {
  final seeder = _RawLegacySeederDb(
    NativeDatabase(dbFile),
    legacyVersion: 2,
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
          is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1))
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
          updated_at INTEGER NOT NULL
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
        INSERT INTO video_histories
          (content_uri, title, last_position_ms, duration_ms, saved_speed, subtitle_delay_ms, last_played_at, is_completed)
        VALUES
          ('file:///v2/cinema.mkv', 'Cinema V2', 90000, 360000, 1.5, 0, 1700001000, 0);
      ''');
      await db.customStatement('''
        INSERT INTO folder_configs (folder_id, folder_name, is_excluded, custom_skip_intro_sec)
        VALUES ('f_movies', 'Movies', 1, 45);
      ''');
      await db.customStatement('''
        INSERT INTO bluetooth_delays (device_name, delay_ms)
        VALUES ('Sony WH-1000XM5', -120);
      ''');
      await db.customStatement('''
        INSERT INTO video_bookmarks (content_uri, position_ms, label, created_at)
        VALUES ('file:///v2/cinema.mkv', 30000, 'Chapter 2', 1700001005);
      ''');
      await db.customStatement('''
        INSERT INTO vault_entries (content_uri, title, duration_ms, added_at)
        VALUES ('file:///v2/private.mp4', 'Private V2', 120000, 1700001010);
      ''');
      await db.customStatement('''
        INSERT INTO favorite_videos (content_uri, added_at)
        VALUES ('file:///v2/cinema.mkv', 1700001020);
      ''');
      await db.customStatement('''
        INSERT INTO playlists (id, name, created_at, updated_at)
        VALUES (1, 'Weekend List', 1700001000, 1700001050);
      ''');
      // Deliberately insert duplicate (playlist_id, content_uri) entries to
      // verify v2 -> v3 upgrade deduplicates before adding the UNIQUE index.
      await db.customStatement('''
        INSERT INTO playlist_items (playlist_id, content_uri, position, added_at)
        VALUES
          (1, 'file:///v2/cinema.mkv', 0, 1700001051),
          (1, 'file:///v2/cinema.mkv', 1, 1700001052),
          (1, 'file:///v2/ep2.mkv', 2, 1700001053);
      ''');
    },
  );
  await seeder.customSelect('SELECT 1').get();
  await seeder.close();
}

void _runV3StoreContractTests(
  String label,
  OHDataStore Function() createStore,
) {
  group('OHDataStore v3 contract ($label)', () {
    late OHDataStore store;

    setUp(() {
      store = createStore();
    });

    tearDown(() async {
      await store.close();
    });

    test('migrateVideoUri updates title & folderName on rename (both new URI and same URI)', () async {
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'content://media/external/video/media/42',
          title: 'Old Title',
          lastPositionMs: 33000,
          durationMs: 120000,
          lastPlayedAt: 5000,
          folderName: const Value('Downloads'),
        ),
      );
      await store.addVaultEntry(
        VaultEntriesCompanion.insert(
          contentUri: 'content://media/external/video/media/42',
          title: 'Old Title',
          durationMs: 120000,
          addedAt: 5001,
        ),
      );
      await store.addBookmark(
        contentUri: 'content://media/external/video/media/42',
        positionMs: 10000,
        label: 'Scene 1',
      );
      await store.toggleFavorite('content://media/external/video/media/42');
      final pid = await store.createPlaylist('Favorites Mix');
      await store.addVideosToPlaylist(
        pid,
        ['content://media/external/video/media/42'],
      );

      // In-place rename: URI unchanged, only title/folderName updated.
      await store.migrateVideoUri(
        'content://media/external/video/media/42',
        'content://media/external/video/media/42',
        newTitle: 'In-Place Renamed',
        newFolderName: 'Cinema',
      );
      var hist = await store.getHistory('content://media/external/video/media/42');
      expect(hist?.title, 'In-Place Renamed');
      expect(hist?.folderName, 'Cinema');
      var vault = await store.getAllVaultEntries();
      expect(vault.single.title, 'In-Place Renamed');

      // Move + rename to brand-new URI.
      await store.migrateVideoUri(
        'content://media/external/video/media/42',
        'content://media/external/video/media/99',
        newTitle: 'Moved & Renamed',
        newFolderName: 'Movies',
      );
      expect(
        await store.getHistory('content://media/external/video/media/42'),
        isNull,
      );
      hist = await store.getHistory('content://media/external/video/media/99');
      expect(hist, isNotNull);
      expect(hist!.title, 'Moved & Renamed');
      expect(hist.folderName, 'Movies');
      expect(hist.lastPositionMs, 33000);

      vault = await store.getAllVaultEntries();
      expect(vault.single.contentUri, 'content://media/external/video/media/99');
      expect(vault.single.title, 'Moved & Renamed');

      final bookmarks =
          await store.getBookmarksByUri('content://media/external/video/media/99');
      expect(bookmarks.length, 1);
      expect(bookmarks.first.label, 'Scene 1');

      final favs = await store.watchFavoriteUris().first;
      expect(favs, {'content://media/external/video/media/99'});

      final items = await store.watchAllPlaylistItems().first;
      expect(
        items.single.contentUri,
        'content://media/external/video/media/99',
      );
    });

    test('migrateFolderPath & migrateVideoUrisBatch migrate folder & audio configs and children', () async {
      await store.upsertFolderConfig(
        FolderConfigsCompanion.insert(
          folderId: 'folder_old',
          folderName: 'Old Folder',
          isExcluded: const Value(true),
          customSkipIntroSec: const Value(65),
        ),
      );
      await store.setAudioFolderFilter(
        'folder_old',
        folderName: 'Old Folder',
        folderPath: '/storage/emulated/0/Old Folder',
        isIncluded: true,
        isExcluded: false,
      );
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///old/ep1.mkv',
          title: 'Ep 1',
          lastPositionMs: 12000,
          durationMs: 60000,
          lastPlayedAt: 1000,
          folderName: const Value('Old Folder'),
        ),
      );

      await store.migrateFolderPath(
        oldFolderId: 'folder_old',
        newFolderId: 'folder_new',
        newFolderName: 'New Folder',
        oldFolderPath: '/storage/emulated/0/Old Folder',
        newFolderPath: '/storage/emulated/0/New Folder',
        movedUriMap: const {'file:///old/ep1.mkv': 'file:///new/ep1.mkv'},
        renamedTitles: const {'file:///old/ep1.mkv': 'Ep 1 HD'},
      );

      expect(await store.getFolderConfig('folder_old'), isNull);
      final newCfg = await store.getFolderConfig('folder_new');
      expect(newCfg?.folderName, 'New Folder');
      expect(newCfg?.isExcluded, isTrue);
      expect(newCfg?.customSkipIntroSec, 65);

      expect(await store.getAudioFolderConfig('folder_old'), isNull);
      final newAudioCfg = await store.getAudioFolderConfig('folder_new');
      expect(newAudioCfg?.folderName, 'New Folder');
      expect(newAudioCfg?.folderPath, '/storage/emulated/0/New Folder');

      final migratedHist = await store.getHistory('file:///new/ep1.mkv');
      expect(migratedHist?.title, 'Ep 1 HD');
      expect(migratedHist?.folderName, 'New Folder');
    });

    test('deleteVideoMetadata updates playlist updatedAt timestamp cleanly', () async {
      final pid = await store.createPlaylist('Queue');
      await store.addVideosToPlaylist(pid, ['file:///a.mp4', 'file:///b.mp4']);
      final beforePlaylist = (await store.watchPlaylists().first).single;
      await Future<void>.delayed(const Duration(milliseconds: 15));

      await store.deleteVideoMetadata('file:///a.mp4');

      final afterPlaylist = (await store.watchPlaylists().first).single;
      expect(
        afterPlaylist.updatedAt,
        greaterThanOrEqualTo(beforePlaylist.updatedAt),
      );
      final items = await store.watchAllPlaylistItems().first;
      expect(items.map((e) => e.contentUri).toList(), ['file:///b.mp4']);
    });

    test('RecycleBinItems CRUD & 30-day expiry queries', () async {
      const baseNow = 1700000000000;
      final expiredDeletedAt =
          baseNow - VideoFileOperationMath.retentionMs - 5000;
      final activeDeletedAt = baseNow - (5 * 24 * 60 * 60 * 1000);

      await store.upsertRecycleBinItems([
        RecycleBinItemsCompanion.insert(
          id: 'rb_expired',
          originalUri: 'file:///Movies/old.mp4',
          originalPath: '/storage/emulated/0/Movies/old.mp4',
          originalParentPath: '/storage/emulated/0/Movies',
          originalFolderName: 'Movies',
          displayName: 'old.mp4',
          itemType: 'video',
          mimeType: const Value('video/mp4'),
          sizeBytes: const Value(5000000),
          durationMs: const Value(60000),
          storageVolumeId: const Value('primary'),
          stagedPath: '/app/.recycle_bin/rb_expired/old.mp4',
          deletedAt: expiredDeletedAt,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(expiredDeletedAt),
        ),
        RecycleBinItemsCompanion.insert(
          id: 'rb_active',
          originalUri: 'file:///Music/pod.mp3',
          originalPath: '/storage/emulated/0/Music/pod.mp3',
          originalParentPath: '/storage/emulated/0/Music',
          originalFolderName: 'Music',
          displayName: 'pod.mp3',
          itemType: 'audio',
          mimeType: const Value('audio/mpeg'),
          sizeBytes: const Value(2000000),
          durationMs: const Value(180000),
          storageVolumeId: const Value('usb_1'),
          storageTreeUri: const Value('content://com.android.externalstorage.documents/tree/USB1'),
          stagedPath: '/app/.recycle_bin/rb_active/pod.mp3',
          deletedAt: activeDeletedAt,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(activeDeletedAt),
        ),
      ]);

      final all = await store.watchRecycleBinItems().first;
      expect(all.map((e) => e.id).toList(), ['rb_active', 'rb_expired']);

      final expired = await store.getExpiredRecycleBinItems(baseNow);
      expect(expired.map((e) => e.id).toList(), ['rb_expired']);

      final deleted = await store.deleteRecycleBinItems(['rb_expired']);
      expect(deleted, 1);
      expect(await store.getRecycleBinItem('rb_expired'), isNull);
      expect((await store.getAllRecycleBinItems()).length, 1);

      await store.clearRecycleBin();
      expect(await store.getAllRecycleBinItems(), isEmpty);
    });

    test('ExternalStorageGrants CRUD & stats update', () async {
      const treeUri =
          'content://com.android.externalstorage.documents/tree/ABCD-1234%3A';
      await store.upsertExternalStorageGrant(
        ExternalStorageGrantsCompanion.insert(
          treeUri: treeUri,
          volumeUuid: const Value('ABCD-1234'),
          displayName: 'SanDisk USB 128GB',
          storageType: const Value('usb'),
          totalBytes: const Value(128000000000),
          availableBytes: const Value(64000000000),
          lastConnectedAt: 1000,
          createdAt: 1000,
        ),
      );

      final grant = await store.getExternalStorageGrant(treeUri);
      expect(grant?.displayName, 'SanDisk USB 128GB');
      expect(grant?.storageType, 'usb');

      await store.updateExternalStorageGrantStats(
        treeUri,
        totalBytes: 128000000000,
        availableBytes: 50000000000,
        lastConnectedAt: 9999,
      );
      final updated = (await store.watchExternalStorageGrants().first).single;
      expect(updated.availableBytes, 50000000000);
      expect(updated.lastConnectedAt, 9999);

      expect(await store.deleteExternalStorageGrant(treeUri), 1);
      expect(await store.getAllExternalStorageGrants(), isEmpty);
    });

    test('AudioFolderConfigs, audio playlists, and combined video+audio media history', () async {
      await store.setAudioFolderFilter(
        'aud_podcasts',
        folderName: 'Podcasts',
        folderPath: '/storage/emulated/0/Podcasts',
        isIncluded: true,
        isExcluded: false,
      );
      final audCfg = await store.getAudioFolderConfig('aud_podcasts');
      expect(audCfg?.isIncluded, isTrue);
      expect(audCfg?.isExcluded, isFalse);

      final vPl = await store.createPlaylist('Action Movies');
      final aPl = await store.createPlaylist('Morning Podcasts', mediaType: 'audio');
      expect(vPl, greaterThan(0));
      expect(aPl, greaterThan(0));

      final videoPlaylists = await store.getPlaylistsByMediaType('video');
      final audioPlaylists = await store.getPlaylistsByMediaType('audio');
      expect(videoPlaylists.map((p) => p.name).toList(), ['Action Movies']);
      expect(audioPlaylists.map((p) => p.name).toList(), ['Morning Podcasts']);

      final watchedAudioPls = await store.watchPlaylistsByMediaType('audio').first;
      expect(watchedAudioPls.single.mediaType, 'audio');

      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///movies/v1.mkv',
          title: 'Movie 1',
          lastPositionMs: 25000,
          durationMs: 120000,
          lastPlayedAt: 2000,
          mediaType: const Value('video'),
          folderName: const Value('Movies'),
        ),
      );
      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///podcasts/ep1.mp3',
          title: 'Podcast 1',
          lastPositionMs: 40000,
          durationMs: 300000,
          lastPlayedAt: 3000,
          mediaType: const Value('audio'),
          folderName: const Value('Podcasts'),
        ),
      );

      final combined = await store.watchRecentMediaHistory(limit: 5).first;
      expect(combined.map((h) => h.contentUri).toList(), [
        'file:///podcasts/ep1.mp3',
        'file:///movies/v1.mkv',
      ]);

      final audioOnly = await store.getRecentMediaHistory(
        limit: 5,
        mediaType: 'audio',
      );
      expect(audioOnly.single.title, 'Podcast 1');
      expect(audioOnly.single.mediaType, 'audio');
      expect(audioOnly.single.folderName, 'Podcasts');
    });

    test('FileReferenceMigrator coordinates trash snapshot -> restore relink -> permanent delete', () async {
      final migratedExt = <String>[];
      final deletedExt = <String>[];
      var widgetSyncCount = 0;

      final migrator = FileReferenceMigrator(
        store,
        onExtendedMetadataMigrate: (oldUri, newUri, {newTitle}) {
          migratedExt.add('$oldUri->$newUri:${newTitle ?? ''}');
        },
        onExtendedMetadataDelete: deletedExt.add,
        onWidgetSyncNeeded: () => widgetSyncCount++,
      );

      await store.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///Movies/clip.mp4',
          title: 'Clip Original',
          lastPositionMs: 55000,
          durationMs: 120000,
          savedSpeed: const Value(1.5),
          lastPlayedAt: 7000,
          mediaType: const Value('video'),
          folderName: const Value('Movies'),
        ),
      );
      await store.addBookmark(
        contentUri: 'file:///Movies/clip.mp4',
        positionMs: 15000,
        label: 'Key Scene',
        createdAtMs: 7001,
      );
      await store.toggleFavorite('file:///Movies/clip.mp4');
      final keepPl = await store.createPlaylist('Keep Me');
      final gonePl = await store.createPlaylist('Deleted Later');
      await store.addVideosToPlaylist(keepPl, ['file:///Movies/clip.mp4']);
      await store.addVideosToPlaylist(gonePl, ['file:///Movies/clip.mp4']);

      // Move to Recycle Bin: snapshots metadata & detaches live rows.
      const deletedAt = 1700005000000;
      await migrator.recordMovedToTrash(
        recycleBinEntry: RecycleBinItemsCompanion.insert(
          id: 'trash_1',
          originalUri: 'file:///Movies/clip.mp4',
          originalPath: '/storage/emulated/0/Movies/clip.mp4',
          originalParentPath: '/storage/emulated/0/Movies',
          originalFolderName: 'Movies',
          displayName: 'clip.mp4',
          itemType: 'video',
          stagedPath: '/app/.recycle_bin/trash_1/clip.mp4',
          deletedAt: deletedAt,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(deletedAt),
        ),
      );

      expect(await store.getHistory('file:///Movies/clip.mp4'), isNull);
      expect(await store.getBookmarksByUri('file:///Movies/clip.mp4'), isEmpty);
      expect(await store.watchFavoriteUris().first, isEmpty);
      expect(await store.watchAllPlaylistItems().first, isEmpty);
      expect(deletedExt, ['file:///Movies/clip.mp4']);
      expect(widgetSyncCount, 1);

      // Delete one playlist before restore to verify restore ignores vanished playlists.
      await store.deletePlaylist(gonePl);

      // Restore to a conflict-resolved new URI.
      final trashed = (await store.getRecycleBinItem('trash_1'))!;
      await migrator.relinkRestoredFromTrash(
        trashedItem: trashed,
        restoredUri: 'file:///Movies/clip (1).mp4',
        restoredTitle: 'Clip (1)',
      );

      expect(await store.getRecycleBinItem('trash_1'), isNull);
      final restoredHist = await store.getHistory('file:///Movies/clip (1).mp4');
      expect(restoredHist, isNotNull);
      expect(restoredHist!.title, 'Clip (1)');
      expect(restoredHist.lastPositionMs, 55000);
      expect(restoredHist.savedSpeed, 1.5);
      expect(restoredHist.folderName, 'Movies');

      final restoredBookmarks =
          await store.getBookmarksByUri('file:///Movies/clip (1).mp4');
      expect(restoredBookmarks.single.label, 'Key Scene');
      expect(await store.watchFavoriteUris().first, {'file:///Movies/clip (1).mp4'});
      final restoredPlItems = await store.watchAllPlaylistItems().first;
      expect(restoredPlItems.length, 1);
      expect(restoredPlItems.single.playlistId, keepPl);
      expect(restoredPlItems.single.contentUri, 'file:///Movies/clip (1).mp4');
      expect(migratedExt, ['file:///Movies/clip.mp4->file:///Movies/clip (1).mp4:Clip (1)']);
      expect(widgetSyncCount, 2);

      // Permanent delete cleans everything up.
      await migrator.cleanupPermanentDelete(['file:///Movies/clip (1).mp4']);
      expect(await store.getHistory('file:///Movies/clip (1).mp4'), isNull);
      expect(await store.watchFavoriteUris().first, isEmpty);
      expect(widgetSyncCount, 3);
    });
  });
}

void main() {
  group('Real SQLite Disk Migration (v1 -> v3 & v2 -> v3) & Persistence', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('oh_db_v3_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('upgrades real SQLite v1 file to v3 preserving all user rows and enabling pragmas', () async {
      final dbFile = File(p.join(tempDir.path, 'legacy_v1.sqlite'));
      await _seedV1DatabaseOnDisk(dbFile);

      final db = OHDatabase(NativeDatabase(dbFile));
      addTearDown(db.close);

      expect(db.schemaVersion, 3);
      final userVersion =
          (await db.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version');
      expect(userVersion, 3);

      final fk = (await db.customSelect('PRAGMA foreign_keys').getSingle())
          .read<int>('foreign_keys');
      expect(fk, 1);

      final busyTimeout =
          (await db.customSelect('PRAGMA busy_timeout').getSingle())
              .read<int>('timeout');
      expect(busyTimeout, 5000);

      final journalMode =
          (await db.customSelect('PRAGMA journal_mode').getSingle())
              .read<String>('journal_mode')
              .toLowerCase();
      expect(journalMode, 'wal');

      // Verify every pre-existing v1 row survived with v3 defaults.
      final hist = await db.getHistory('file:///v1/movie.mkv');
      expect(hist, isNotNull);
      expect(hist!.title, 'Legacy V1 Movie');
      expect(hist.lastPositionMs, 45000);
      expect(hist.savedSpeed, 1.25);
      expect(hist.subtitleDelayMs, -200);
      expect(hist.mediaType, 'video');
      expect(hist.folderName, '');

      final folder = await db.getFolderConfig('f_anime');
      expect(folder?.folderName, 'Anime');
      expect(folder?.customSkipIntroSec, 90);

      expect(await db.getBluetoothDelay('Galaxy Buds'), 150);

      final bookmarks = await db.getBookmarksByUri('file:///v1/movie.mkv');
      expect(bookmarks.single.label, 'Intro Peak');

      final vault = await db.getAllVaultEntries();
      expect(vault.single.title, 'V1 Secret');

      // New v2 & v3 tables work cleanly after upgrade.
      final audioPl = await db.createPlaylist('Upgraded Audio', mediaType: 'audio');
      expect(audioPl, greaterThan(0));
      expect((await db.getPlaylistsByMediaType('audio')).single.name, 'Upgraded Audio');
    });

    test('upgrades real SQLite v2 file to v3 preserving all 8 tables & deduplicating playlist_items', () async {
      final dbFile = File(p.join(tempDir.path, 'legacy_v2.sqlite'));
      await _seedV2DatabaseOnDisk(dbFile);

      final db = OHDatabase(NativeDatabase(dbFile));
      addTearDown(db.close);

      // Verify all pre-existing v2 rows survived.
      final hist = await db.getHistory('file:///v2/cinema.mkv');
      expect(hist, isNotNull);
      expect(hist!.title, 'Cinema V2');
      expect(hist.lastPositionMs, 90000);
      expect(hist.mediaType, 'video');
      expect(hist.folderName, '');

      final folder = await db.getFolderConfig('f_movies');
      expect(folder?.isExcluded, isTrue);
      expect(folder?.customSkipIntroSec, 45);

      expect(await db.getBluetoothDelay('Sony WH-1000XM5'), -120);
      expect((await db.getBookmarksByUri('file:///v2/cinema.mkv')).single.label, 'Chapter 2');
      expect((await db.getAllVaultEntries()).single.title, 'Private V2');
      expect(await db.watchFavoriteUris().first, {'file:///v2/cinema.mkv'});

      final playlists = await db.watchPlaylists().first;
      expect(playlists.single.name, 'Weekend List');
      expect(playlists.single.mediaType, 'video');

      // Duplicate (1, 'file:///v2/cinema.mkv') must have been deduplicated.
      final items = await db.watchAllPlaylistItems().first;
      expect(items.map((i) => i.contentUri).toList(), [
        'file:///v2/cinema.mkv',
        'file:///v2/ep2.mkv',
      ]);

      // Verify required v3 indexes exist in sqlite_master.
      final indexRows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index'",
          )
          .get();
      final indexNames = indexRows.map((r) => r.read<String>('name')).toSet();
      expect(
        indexNames,
        containsAll([
          'idx_playlist_items_unique',
          'idx_recycle_bin_expires_at',
          'idx_recycle_bin_deleted_at',
          'idx_recycle_bin_item_type',
        ]),
      );

      // Unique index rejects raw duplicate insert into playlist_items.
      await expectLater(
        db.customStatement(
          "INSERT INTO playlist_items (playlist_id, content_uri, position, added_at) "
          "VALUES (1, 'file:///v2/cinema.mkv', 9, 1700009999)",
        ),
        throwsA(anything),
      );
    });

    test('persists v3 tables across close and reopen on disk', () async {
      final dbFile = File(p.join(tempDir.path, 'persist_v3.sqlite'));

      final db1 = OHDatabase(NativeDatabase(dbFile));
      await db1.upsertRecycleBinItem(
        RecycleBinItemsCompanion.insert(
          id: 'rb_disk_1',
          originalUri: 'file:///Movies/disk.mkv',
          originalPath: '/storage/emulated/0/Movies/disk.mkv',
          originalParentPath: '/storage/emulated/0/Movies',
          originalFolderName: 'Movies',
          displayName: 'disk.mkv',
          itemType: 'video',
          stagedPath: '/app/.recycle_bin/rb_disk_1/disk.mkv',
          deletedAt: 10000,
          expiresAt: VideoFileOperationMath.computeExpiresAtMs(10000),
        ),
      );
      await db1.upsertExternalStorageGrant(
        ExternalStorageGrantsCompanion.insert(
          treeUri: 'content://ext/tree/USB',
          displayName: 'USB Drive',
          lastConnectedAt: 5000,
          createdAt: 4000,
        ),
      );
      await db1.setAudioFolderFilter(
        'aud_1',
        folderName: 'Audiobooks',
        folderPath: '/storage/emulated/0/Audiobooks',
        isIncluded: true,
        isExcluded: false,
      );
      await db1.createPlaylist('Audio Mix', mediaType: 'audio');
      await db1.close();

      // Reopen from disk and assert every row persisted.
      final db2 = OHDatabase(NativeDatabase(dbFile));
      addTearDown(db2.close);

      expect((await db2.getRecycleBinItem('rb_disk_1'))?.displayName, 'disk.mkv');
      expect(
        (await db2.getExternalStorageGrant('content://ext/tree/USB'))?.displayName,
        'USB Drive',
      );
      expect(
        (await db2.getAudioFolderConfig('aud_1'))?.folderName,
        'Audiobooks',
      );
      expect(
        (await db2.getPlaylistsByMediaType('audio')).single.name,
        'Audio Mix',
      );
    });
  });

  _runV3StoreContractTests(
    'OHDatabase (SQLite)',
    () => OHDatabase(NativeDatabase.memory()),
  );
  _runV3StoreContractTests(
    'InMemoryOHStore',
    () => InMemoryOHStore(),
  );
}
