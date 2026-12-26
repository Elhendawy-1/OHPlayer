import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/media/library_query_processor.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/widget/continue_watching_widget_sync_service.dart';

class _NoopWidgetBridge extends OHPlatformBridge {
  @override
  Future<bool> updateContinueWatchingWidgetItems(
    List<ContinueWatchingWidgetItem> items, {
    int maxItems = 5,
    int? accentColorInt,
  }) async =>
      true;

  @override
  Future<bool> clearContinueWatchingWidget() async => true;
}

VideoItem _video({
  required int id,
  required String uri,
  required String title,
  String folderId = 'movies',
  String filePath = '',
  int durationMs = 600000,
  int lastPositionMs = 0,
  int lastPlayedAt = 0,
  bool isCompleted = false,
}) {
  return VideoItem(
    id: id,
    contentUri: uri,
    displayName: '$title.mp4',
    title: title,
    folderId: folderId,
    folderName: 'Movies',
    durationMs: durationMs,
    sizeBytes: 1000000,
    width: 1920,
    height: 1080,
    dateAddedSec: 1000 + id,
    filePath: filePath,
    lastPositionMs: lastPositionMs,
    lastPlayedAt: lastPlayedAt,
    isCompleted: isCompleted,
  );
}

VideoHistory _hist({
  required String uri,
  required String title,
  required int lastPositionMs,
  required int lastPlayedAt,
  int durationMs = 600000,
  bool isCompleted = false,
}) {
  return VideoHistory(
    contentUri: uri,
    title: title,
    lastPositionMs: lastPositionMs,
    durationMs: durationMs,
    savedSpeed: 1.0,
    subtitleDelayMs: 0,
    lastPlayedAt: lastPlayedAt,
    isCompleted: isCompleted,
    mediaType: 'video',
    folderName: 'Movies',
  );
}

void main() {
  group('Continue Watching regression tests', () {
    test('rapid A -> B -> C switching puts C first', () {
      final videos = [
        _video(
          id: 1,
          uri: 'content://media/video/1',
          title: 'Video A',
          lastPositionMs: 2500,
          lastPlayedAt: 100,
        ),
        _video(
          id: 2,
          uri: 'content://media/video/2',
          title: 'Video B',
          lastPositionMs: 3000,
          lastPlayedAt: 200,
        ),
        _video(
          id: 3,
          uri: 'content://media/video/3',
          title: 'Video C',
          lastPositionMs: 1500,
          lastPlayedAt: 300,
        ),
      ];

      final cw = LibraryQueryProcessor.extractContinueWatching(videos, const {});
      expect(cw.map((v) => v.title).toList(), ['Video C', 'Video B', 'Video A']);
    });

    test('short 2-second playback qualifies for Continue Watching', () {
      final shortPlayed = _video(
        id: 10,
        uri: 'content://media/video/10',
        title: 'Quick Clip',
        durationMs: 120000,
        lastPositionMs: 2000,
        lastPlayedAt: 5000,
      );
      final notStarted = _video(
        id: 11,
        uri: 'content://media/video/11',
        title: 'Unplayed Clip',
        durationMs: 120000,
        lastPositionMs: 500,
        lastPlayedAt: 6000,
      );
      final noTimestamp = _video(
        id: 12,
        uri: 'content://media/video/12',
        title: 'No Timestamp',
        durationMs: 120000,
        lastPositionMs: 2000,
        lastPlayedAt: 0,
      );

      expect(shortPlayed.isInProgress, isTrue);
      expect(notStarted.isInProgress, isFalse);
      expect(noTimestamp.isInProgress, isTrue);

      final cw = LibraryQueryProcessor.extractContinueWatching(
        [shortPlayed, notStarted, noTimestamp],
        const {},
      );
      expect(cw.map((v) => v.id).toList(), [10, 12]);
    });

    test('mergeHistory matches exact URI first and falls back to normalized path/URI', () {
      final videos = [
        _video(
          id: 1,
          uri: 'content://media/video/1',
          title: 'Exact Match',
          filePath: '/storage/emulated/0/Movies/Exact.mp4',
        ),
        _video(
          id: 2,
          uri: 'content://media/video/2',
          title: 'Fallback Match',
          filePath: '/storage/emulated/0/Movies/Fallback%20Video.mp4',
        ),
      ];

      final history = {
        'content://media/video/1': _hist(
          uri: 'content://media/video/1',
          title: 'Exact Match',
          lastPositionMs: 42000,
          lastPlayedAt: 2000,
        ),
        'file:///storage/emulated/0/Movies/Fallback%2520Video.mp4': _hist(
          uri: 'file:///storage/emulated/0/Movies/Fallback%2520Video.mp4',
          title: 'Fallback Match',
          lastPositionMs: 15000,
          lastPlayedAt: 3000,
        ),
      };

      final merged = LibraryQueryProcessor.mergeHistory(videos, history);
      expect(merged[0].lastPositionMs, 42000);
      expect(merged[1].lastPositionMs, 15000);
      expect(merged[1].lastPlayedAt, 3000);
    });

    test('completed media and missing/invalid entries are excluded safely', () {
      final videos = [
        _video(
          id: 1,
          uri: 'content://media/video/done',
          title: 'Done',
          lastPositionMs: 50000,
          lastPlayedAt: 9000,
          isCompleted: true,
        ),
        _video(
          id: 2,
          uri: 'content://media/video/95pct',
          title: 'Almost Done',
          durationMs: 100000,
          lastPositionMs: 95000,
          lastPlayedAt: 8000,
        ),
        _video(
          id: 3,
          uri: '',
          title: 'Missing URI',
          lastPositionMs: 5000,
          lastPlayedAt: 7000,
        ),
        _video(
          id: 4,
          uri: 'content://media/video/valid',
          title: 'Valid',
          lastPositionMs: 5000,
          lastPlayedAt: 6000,
        ),
      ];

      final cw = LibraryQueryProcessor.extractContinueWatching(videos, const {});
      expect(cw.map((v) => v.id).toList(), [4]);
    });

    test('ContinueWatchingWidgetSyncService sorts video + audio strictly by lastPlayedAt desc', () async {
      final store = InMemoryOHStore();
      final bridge = _NoopWidgetBridge();
      addTearDown(() async {
        bridge.dispose();
        await store.close();
      });

      await store.upsertHistory(const VideoHistoriesCompanion(
        contentUri: Value('content://video/a'),
        title: Value('Video A'),
        lastPositionMs: Value(5000),
        durationMs: Value(60000),
        lastPlayedAt: Value(1000),
        isCompleted: Value(false),
        mediaType: Value('video'),
      ));
      await store.upsertHistory(const VideoHistoriesCompanion(
        contentUri: Value('content://audio/b'),
        title: Value('Audio B'),
        lastPositionMs: Value(8000),
        durationMs: Value(120000),
        lastPlayedAt: Value(4000),
        isCompleted: Value(false),
        mediaType: Value('audio'),
      ));
      await store.upsertHistory(const VideoHistoriesCompanion(
        contentUri: Value('content://video/c'),
        title: Value('Video C'),
        lastPositionMs: Value(12000),
        durationMs: Value(60000),
        lastPlayedAt: Value(3000),
        isCompleted: Value(false),
        mediaType: Value('video'),
      ));

      final service = ContinueWatchingWidgetSyncService(
        store: store,
        bridge: bridge,
      );
      addTearDown(service.dispose);

      final items = await service.buildWidgetItems();
      expect(
        items.map((e) => e.uri).toList(),
        ['content://audio/b', 'content://video/c', 'content://video/a'],
      );
    });
  });
}
