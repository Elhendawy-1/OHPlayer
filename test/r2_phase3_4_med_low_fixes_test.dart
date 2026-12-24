import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/util/formatters.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/video_file_operation_math.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/skip/custom_skip_controller.dart';
import 'package:oh_player/player/subtitle/arabic_subtitle_normalizer.dart';
import 'package:oh_player/player/subtitle/srt_subtitle_parser.dart';
import 'package:oh_player/player/tools/ab_repeat_controller.dart';
import 'package:oh_player/player/tools/bookmark_label_formatter.dart';
import 'package:oh_player/player/tools/video_chapter.dart';
import 'package:oh_player/ui/player/custom_skip_controls.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_overlays.dart';

void main() {
  test('M5: SrtSubtitleParser splits whitespace-padded blank lines and ignores plain Dialogue text', () {
    const srt = '1\n00:00:01,000 --> 00:00:03,000\nDialogue: hello\n   \n2\n00:00:04,000 --> 00:00:06,000\nSecond line\n';
    final cues = SrtSubtitleParser.parse(srt);
    expect(cues.length, 2);
    expect(cues[0].text, 'Dialogue: hello');
    expect(cues[1].text, 'Second line');
  });

  test('M6: ArabicSubtitleNormalizer avoids Latin-1 false positive and detects diacritized ISO-8859-6', () {
    // "café" in Windows-1252 / Latin-1: c a f 0xE9
    final cafe = Uint8List.fromList([0x63, 0x61, 0x66, 0xE9]);
    final cafeRes = ArabicSubtitleNormalizer.decodeToUtf8(cafe);
    expect(cafeRes.detectedCharset, 'WINDOWS-1256');

    // ISO-8859-6 Arabic word with distinct byte 0xE7 + base letters 0xC8 0xE4
    final isoSample = Uint8List.fromList([0xC8, 0xE4, 0xE7, 0xAC]);
    final isoRes = ArabicSubtitleNormalizer.decodeToUtf8(isoSample);
    expect(isoRes.detectedCharset, 'ISO-8859-6');
  });

  test('M8: CustomSkipController stacks from previous target even when currentPosition lags', () {
    final ctrl = CustomSkipController(stackWindowMs: 900);
    final t1 = ctrl.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: 10000,
      durationMs: 120000,
      backwardSeconds: 10,
      forwardSeconds: 10,
      nowMs: 1000,
    );
    expect(t1.targetPositionMs, 20000);
    // Simulate lagged engine position (still 10000ms)
    final t2 = ctrl.computeSkip(
      direction: SkipDirection.forward,
      currentPositionMs: 10000,
      durationMs: 120000,
      backwardSeconds: 10,
      forwardSeconds: 10,
      nowMs: 1200,
    );
    expect(t2.targetPositionMs, 30000);
  });

  test('M10: InMemoryOHStore upserts missing rows in setFolderExcluded and updateFolderSkipIntro', () async {
    final store = InMemoryOHStore();
    expect(await store.setFolderExcluded('new_folder', true), 1);
    final cfg1 = await store.getFolderConfig('new_folder');
    expect(cfg1?.isExcluded, isTrue);

    expect(await store.updateFolderSkipIntro('skip_folder', 45), 1);
    final cfg2 = await store.getFolderConfig('skip_folder');
    expect(cfg2?.customSkipIntroSec, 45);
    await store.close();
  });

  test('M13: Formatters.formatClockTime supports localized AM/PM and BookmarkLabelFormatter clears Marker', () {
    final morning = DateTime(2026, 1, 1, 9, 5);
    expect(
      Formatters.formatClockTime(morning, amLabel: 'ص', pmLabel: 'م'),
      '9:05 ص',
    );
    expect(BookmarkLabelFormatter.editableInitialName('Marker'), '');
  });

  test('L2: ABRepeatController.setPointB clamps to durationMs and aligns boundary with setPointA', () {
    const start = ABRepeatState(pointAMs: 9800);
    final b = ABRepeatController.setPointB(start, 9900, durationMs: 10000);
    expect(b.pointBMs, 10000);
    expect(b.pointAMs, 9500);
    final a = ABRepeatController.setPointA(const ABRepeatState(pointBMs: 1500), 1000);
    expect(a.pointBMs, 1500);
  });

  test('L3: ChapterExtractor sorts out-of-order chapters by startMs', () {
    const json = '[{"title":"Late","time":30},{"title":"Early","time":5}]';
    final chapters = ChapterExtractor.parseMpvChapterListJson(json, 60000);
    expect(chapters.length, 2);
    expect(chapters[0].title, 'Early');
    expect(chapters[0].startMs, 5000);
    expect(chapters[0].endMs, 30000);
    expect(chapters[1].title, 'Late');
  });

  test('L4: VideoFileOperationMath.sanitizeFolderName strips control chars and trailing dots after truncation', () {
    final raw = '${'a' * 63}.b\u0007\u0000';
    final cleaned = VideoFileOperationMath.sanitizeFolderName(raw);
    expect(cleaned.contains('\u0007'), isFalse);
    expect(cleaned.endsWith('.'), isFalse);
    expect(cleaned.length, lessThanOrEqualTo(64));
  });

  test('L8: OHPlatformBridge returns empty stream after dispose', () async {
    final bridge = OHPlatformBridge();
    bridge.dispose();
    expect(await bridge.events.isEmpty, isTrue);
  });

  testWidgets('M15: LockOverlayBadge in Kids Lock requires long press on mode toggle', (tester) async {
    var toggled = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: Scaffold(
          body: LockOverlayBadge(
            lockMode: LockMode.kidsLock,
            accent: Colors.blue,
            onUnlock: () {},
            onToggleKidsLock: () => toggled = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.child_care_rounded));
    await tester.pump();
    expect(toggled, isFalse);

    await tester.longPress(find.byIcon(Icons.child_care_rounded));
    await tester.pump();
    expect(toggled, isTrue);
  });

  testWidgets('L7: LiveSkipDurationPicker shows inline error for invalid range', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: Scaffold(
          body: LiveSkipDurationPicker(
            direction: SkipDirection.forward,
            currentSeconds: 10,
            onSelect: (_) {},
            onDismiss: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('Apply'));
    await tester.pump();
    expect(find.text('Enter 1-300 seconds'), findsOneWidget);
  });
}
