import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/db/oh_database.dart';

void _runContractTests(String label, OHDataStore Function() createStore) {
  group(label, () {
    late OHDataStore db;

    setUp(() {
      db = createStore();
    });

    tearDown(() async {
      await db.close();
    });

    test('VideoHistory upsert, read, delete, and clear', () async {
      await db.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///movie.mkv',
          title: 'Test Movie',
          lastPositionMs: 42000,
          durationMs: 120000,
          lastPlayedAt: 1000,
        ),
      );
      final row = await db.getHistory('file:///movie.mkv');
      expect(row, isNotNull);
      expect(row!.title, 'Test Movie');
      expect(row.lastPositionMs, 42000);

      await db.deleteHistoryByUri('file:///movie.mkv');
      expect(await db.getHistory('file:///movie.mkv'), isNull);

      await db.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///movie2.mkv',
          title: 'Test Movie 2',
          lastPositionMs: 10000,
          durationMs: 60000,
          lastPlayedAt: 2000,
        ),
      );
      await db.clearHistory();
      expect(await db.getHistory('file:///movie2.mkv'), isNull);
    });

    test('watchAllHistory and watchRecentMediaHistory emit immediately on upsert sorted by lastPlayedAt desc',
        () async {
      final allEvents = <List<String>>[];
      final recentVideoEvents = <List<String>>[];
      final allSub = db.watchAllHistory().listen(
        (rows) => allEvents.add(rows.map((r) => r.contentUri).toList()),
      );
      final recentSub = db
          .watchRecentMediaHistory(limit: 10, mediaType: 'video')
          .listen(
            (rows) =>
                recentVideoEvents.add(rows.map((r) => r.contentUri).toList()),
          );
      addTearDown(() async {
        await allSub.cancel();
        await recentSub.cancel();
      });

      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(allEvents.last, isEmpty);

      await db.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///video_1.mkv',
          title: 'Video 1',
          lastPositionMs: 12000,
          durationMs: 120000,
          lastPlayedAt: 1000,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(allEvents.last, ['file:///video_1.mkv']);
      expect(recentVideoEvents.last, ['file:///video_1.mkv']);

      await db.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///video_2.mkv',
          title: 'Video 2',
          lastPositionMs: 18000,
          durationMs: 120000,
          lastPlayedAt: 2000,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(allEvents.last, ['file:///video_2.mkv', 'file:///video_1.mkv']);
      expect(
        recentVideoEvents.last,
        ['file:///video_2.mkv', 'file:///video_1.mkv'],
      );

      // Re-watching video 1 moves it back to #1 immediately.
      await db.upsertHistory(
        VideoHistoriesCompanion.insert(
          contentUri: 'file:///video_1.mkv',
          title: 'Video 1',
          lastPositionMs: 36000,
          durationMs: 120000,
          lastPlayedAt: 3000,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(allEvents.last, ['file:///video_1.mkv', 'file:///video_2.mkv']);
      expect(
        recentVideoEvents.last,
        ['file:///video_1.mkv', 'file:///video_2.mkv'],
      );
    });

    test('FolderConfig upsert, exclude, and skip intro update', () async {
      await db.upsertFolderConfig(
        FolderConfigsCompanion.insert(
          folderId: 'movies',
          folderName: 'Movies',
          isExcluded: const Value(true),
          customSkipIntroSec: const Value(85),
        ),
      );
      final cfg = await db.getFolderConfig('movies');
      expect(cfg?.isExcluded, isTrue);
      expect(cfg?.customSkipIntroSec, 85);

      await db.setFolderExcluded('movies', false);
      await db.updateFolderSkipIntro('movies', 30);
      final updated = await db.getFolderConfig('movies');
      expect(updated?.isExcluded, isFalse);
      expect(updated?.customSkipIntroSec, 30);
    });

    test('BluetoothDelay clamps to [-2000, 2000]', () async {
      await db.setBluetoothDelay('Galaxy Buds2 Pro', 5000);
      expect(await db.getBluetoothDelay('Galaxy Buds2 Pro'), 2000);

      await db.setBluetoothDelay('Galaxy Buds2 Pro', -3000);
      expect(await db.getBluetoothDelay('Galaxy Buds2 Pro'), -2000);
    });

    test('Bookmarks add, get, rename, and delete', () async {
      final id = await db.addBookmark(
        contentUri: 'file:///clip.mp4',
        positionMs: 15000,
        label: 'Opening Scene',
        createdAtMs: 500,
      );
      await db.renameBookmark(id, 'Epic Fight');
      final list = await db.getBookmarksByUri('file:///clip.mp4');
      expect(list.length, 1);
      expect(list.first.label, 'Epic Fight');

      await db.deleteBookmark(id);
      final after = await db.watchBookmarksForVideo('file:///clip.mp4').first;
      expect(after, isEmpty);
    });

    test('VaultEntries add, getAll, and remove', () async {
      await db.addVaultEntry(
        VaultEntriesCompanion.insert(
          contentUri: 'file:///secret.mp4',
          title: 'Secret',
          durationMs: 60000,
          addedAt: 2000,
        ),
      );
      final list = await db.getAllVaultEntries();
      expect(list.length, 1);
      expect(list.first.title, 'Secret');

      await db.removeVaultEntry('file:///secret.mp4');
      expect(await db.watchVaultEntries().first, isEmpty);
    });
  });
}

void main() {
  _runContractTests('OHDatabase (SQLite)', () => OHDatabase(NativeDatabase.memory()));
  _runContractTests('InMemoryOHStore (Web QA)', () => InMemoryOHStore());
}
