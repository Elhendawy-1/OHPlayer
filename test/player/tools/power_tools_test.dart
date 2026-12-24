import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/player/streaming/streaming_ux_math.dart';
import 'package:oh_player/player/thumbnail/seekbar_thumbnail_cache.dart';
import 'package:oh_player/player/tools/ab_repeat_controller.dart';
import 'package:oh_player/player/tools/bookmark_label_formatter.dart';
import 'package:oh_player/player/tools/sleep_timer_controller.dart';
import 'package:oh_player/player/tools/video_chapter.dart';

void main() {
  test('StreamingUxMath computes endsAt, skip intro, and next episode', () {
    final endsAt = StreamingUxMath.computeEndsAtEpochMs(
      nowEpochMs: 1000,
      positionMs: 0,
      durationMs: 60000,
      playbackSpeed: 2.0,
    );
    expect(endsAt, 31000);

    expect(
      StreamingUxMath.shouldShowSkipIntro(
        positionMs: 10000,
        durationMs: 120000,
        introEndSec: 30,
      ),
      isTrue,
    );
    expect(
      StreamingUxMath.shouldShowSkipIntro(
        positionMs: 35000,
        durationMs: 120000,
        introEndSec: 30,
      ),
      isFalse,
    );

    expect(
      StreamingUxMath.shouldShowNextEpisode(
        positionMs: 100000,
        durationMs: 120000,
        hasNextEpisode: true,
        outroThresholdSec: 30,
      ),
      isTrue,
    );
  });

  test('ABRepeatController sets points, swaps if reversed, and loops', () {
    var st = ABRepeatController.setPointA(const ABRepeatState(), 5000);
    st = ABRepeatController.setPointB(st, 15000);
    expect(st.isActive, isTrue);
    expect(ABRepeatController.shouldLoopBack(st, 14000), isNull);
    expect(ABRepeatController.shouldLoopBack(st, 15000), 5000);

    // Reversed B < A auto-swaps
    final swapped = ABRepeatController.setPointB(
      const ABRepeatState(pointAMs: 10000),
      4000,
    );
    expect(swapped.pointAMs, 4000);
    expect(swapped.pointBMs, 10000);
  });

  test('SleepTimerController ticks countdown and formats remaining time', () {
    final mode = SleepTimerController.startMinutes(2);
    expect(SleepTimerController.formatRemaining(mode), '02:00');
    final res1 = SleepTimerController.tick(mode, 60000);
    expect(res1.shouldPause, isFalse);
    expect(SleepTimerController.formatRemaining(res1.mode), '01:00');
    final res2 = SleepTimerController.tick(res1.mode, 65000);
    expect(res2.shouldPause, isTrue);
    expect(res2.mode, isA<SleepTimerOff>());

    expect(
      SleepTimerController.shouldPauseOnVideoEnd(
        SleepTimerController.startEndOfVideo(),
      ),
      isTrue,
    );
  });

  test('ChapterExtractor parses libmpv chapter-list JSON and finds active index',
      () {
    const json = '[{"title":"Intro","time":0},{"title":"Act 1","time":12.5}]';
    final chapters = ChapterExtractor.parseMpvChapterListJson(json, 60000);
    expect(chapters.length, 2);
    expect(chapters[0].endMs, 12500);
    expect(chapters[1].title, 'Act 1');
    expect(chapters[1].endMs, 60000);
    expect(ChapterExtractor.findCurrentChapterIndex(chapters, 15000), 1);
  });

  test('BookmarkLabelFormatter strips legacy timestamps', () {
    expect(BookmarkLabelFormatter.editableInitialName('Bookmark @ 01:23'), '');
    expect(BookmarkLabelFormatter.editableInitialName('Cool scene'), 'Cool scene');
    expect(BookmarkLabelFormatter.resolveSavedLabel('  ', 'Scene'), 'Scene');
  });

  test('SeekbarThumbnailCache enforces byte-budget LRU eviction', () {
    final cache = SeekbarThumbnailCache(
      bridge: OHPlatformBridge(),
      maxBytes: 100,
    );
    cache.putForTest('a', 1000, Uint8List(40));
    cache.putForTest('a', 2000, Uint8List(40));
    cache.putForTest('a', 3000, Uint8List(40));
    expect(cache.totalBytes, lessThanOrEqualTo(100));
    expect(cache.entryCount, 2);
    cache.clear();
    expect(cache.totalBytes, 0);
  });
}
