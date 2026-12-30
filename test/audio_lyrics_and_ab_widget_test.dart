import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/store/audio_lyrics_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/audio/audio_lyrics_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLyricsBridge extends OHPlatformBridge {
  _FakeLyricsBridge({
    this.readResult = const AudioLyricsReadResult(),
  });

  AudioLyricsReadResult readResult;
  SidecarLyricsWriteResult writeResult = const SidecarLyricsWriteResult(
    success: true,
    writtenToFile: true,
    path: '/storage/emulated/0/Music/sample.lrc',
  );
  String? lastWrittenFilePath;
  String? lastWrittenContent;

  @override
  Future<AudioLyricsReadResult> readAudioLyrics(
    String uri, {
    String filePath = '',
  }) async {
    return readResult;
  }

  @override
  Future<SidecarLyricsWriteResult> writeSidecarLyrics({
    required String filePath,
    required String content,
  }) async {
    lastWrittenFilePath = filePath;
    lastWrittenContent = content;
    return writeResult;
  }
}

const _sampleTrack = AudioItem(
  id: 101,
  contentUri: 'content://media/external/audio/media/101',
  title: 'Midnight Jazz',
  artist: 'Studio Sessions',
  album: 'Late Night',
  durationMs: 60000,
  sizeBytes: 4200000,
  formatBadge: 'MP3',
  filePath: '/storage/emulated/0/Music/midnight_jazz.mp3',
);

const _sampleSyncedLrc = '''
[ti:Midnight Jazz]
[00:05.00]Opening sax melody
[00:12.00]Soft piano chords enter
[00:20.00]Walking bassline groove
[00:32.00]Late night city glow
''';

Widget _wrapApp({
  required _FakeLyricsBridge bridge,
  required Widget child,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      platformBridgeProvider.overrideWithValue(bridge),
    ],
    child: MaterialApp(
      locale: locale,
      theme: OHTheme.amoled(AccentPreset.galaxyBlue),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AudioLyricsNotifier store', () {
    test('loads native lyrics, persists user edits, offset, and sidecar export',
        () async {
      final bridge = _FakeLyricsBridge(
        readResult: const AudioLyricsReadResult(
          found: true,
          text: _sampleSyncedLrc,
          source: 'sidecar_lrc',
          sidecarPath: '/storage/emulated/0/Music/midnight_jazz.lrc',
        ),
      );

      final container = ProviderContainer(
        overrides: [platformBridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(audioLyricsProvider.notifier);
      final loaded = await notifier.loadLyricsForTrack(_sampleTrack);

      expect(loaded.isSynced, isTrue);
      expect(loaded.source, AudioLyricsSource.sidecarLrc);
      expect(loaded.lines.length, 4);

      await notifier.setOffsetMs(_sampleTrack.contentUri, 500);
      expect(
        container.read(audioLyricsProvider).documentFor(_sampleTrack.contentUri)?.offsetMs,
        500,
      );

      final saveRes = await notifier.saveLyrics(
        _sampleTrack,
        '[00:02.00]Edited line one\n[00:08.50]Edited line two',
        exportSidecar: true,
      );
      expect(saveRes.document.source, AudioLyricsSource.userSaved);
      expect(saveRes.document.lines.length, 2);
      expect(saveRes.exportedSidecar, isTrue);
      expect(bridge.lastWrittenFilePath, _sampleTrack.filePath);
      expect(bridge.lastWrittenContent, contains('[00:02.00]Edited line one'));

      // Re-create container to confirm SharedPreferences persistence.
      final container2 = ProviderContainer(
        overrides: [platformBridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(container2.dispose);
      final reloaded = await container2
          .read(audioLyricsProvider.notifier)
          .loadLyricsForTrack(_sampleTrack);
      expect(reloaded.source, AudioLyricsSource.userSaved);
      expect(reloaded.lines.first.text, 'Edited line one');

      await container2
          .read(audioLyricsProvider.notifier)
          .clearUserLyrics(_sampleTrack.contentUri);
      expect(
        container2
            .read(audioLyricsProvider)
            .hasUserLyrics(_sampleTrack.contentUri),
        isFalse,
      );
    });

    test('migrates track URI and round-trips exportJson / importJson',
        () async {
      final bridge = _FakeLyricsBridge();
      final container = ProviderContainer(
        overrides: [platformBridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(audioLyricsProvider.notifier);
      await notifier.saveLyrics(
        _sampleTrack,
        '[00:01.00]Migrated verse',
      );
      await notifier.setOffsetMs(_sampleTrack.contentUri, -250);

      const newUri = 'content://media/external/audio/media/999';
      await notifier.migrateTrackUri(_sampleTrack.contentUri, newUri);

      final stateAfterMigrate = container.read(audioLyricsProvider);
      expect(stateAfterMigrate.hasUserLyrics(_sampleTrack.contentUri), isFalse);
      expect(stateAfterMigrate.hasUserLyrics(newUri), isTrue);
      expect(stateAfterMigrate.offsetOverrideFor(newUri), -250);

      final exported = notifier.exportJson();

      // Fresh container imports backup JSON cleanly
      SharedPreferences.setMockInitialValues({});
      final restoredContainer = ProviderContainer(
        overrides: [platformBridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(restoredContainer.dispose);
      final restoredNotifier =
          restoredContainer.read(audioLyricsProvider.notifier);
      await restoredNotifier.importJson(exported);

      final restoredState = restoredContainer.read(audioLyricsProvider);
      expect(restoredState.hasUserLyrics(newUri), isTrue);
      expect(restoredState.offsetOverrideFor(newUri), -250);
      expect(
        restoredState.documentFor(newUri)?.lines.single.text,
        'Migrated verse',
      );
    });
  });

  group('AudioLyricsSheet widget', () {
    testWidgets('displays synced lyrics, seeks on tap, and nudges offset',
        (tester) async {
      final bridge = _FakeLyricsBridge(
        readResult: const AudioLyricsReadResult(
          found: true,
          text: _sampleSyncedLrc,
          source: 'embedded',
        ),
      );
      final soughtMs = <int>[];
      var currentPos = 13000;

      await tester.pumpWidget(
        _wrapApp(
          bridge: bridge,
          child: AudioLyricsSheet(
            track: _sampleTrack,
            getPositionMs: () => currentPos,
            onSeekMs: soughtMs.add,
            onSetAbRepeatRange: (_, _) {},
            onClearAbRepeat: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Synced .lrc'), findsOneWidget);
      expect(find.text('Opening sax melody'), findsOneWidget);
      expect(find.text('Walking bassline groove'), findsOneWidget);

      // Tap line index 2 ([00:20.00]) -> seeks to 20000ms
      await tester.tap(find.byKey(const ValueKey('lyric_line_2')));
      await tester.pump();
      expect(soughtMs, [20000]);

      // Nudge offset +500ms and verify tap-to-seek accounts for offset
      await tester.tap(find.byKey(const ValueKey('lyrics_offset_plus')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lyrics_offset_value')),
          matching: find.textContaining('+500ms'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('lyric_line_2')));
      await tester.pump();
      expect(soughtMs.last, 19500);
    });

    testWidgets('line-based A-B repeat selects A and B, invokes callbacks, and clears',
        (tester) async {
      final bridge = _FakeLyricsBridge(
        readResult: const AudioLyricsReadResult(
          found: true,
          text: _sampleSyncedLrc,
          source: 'embedded',
        ),
      );
      ({int start, int end})? capturedRange;
      var clearCount = 0;

      await tester.pumpWidget(
        _wrapApp(
          bridge: bridge,
          child: AudioLyricsSheet(
            track: _sampleTrack,
            getPositionMs: () => 5000,
            onSeekMs: (_) {},
            onSetAbRepeatRange: (s, e) => capturedRange = (start: s, end: e),
            onClearAbRepeat: () => clearCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enable A-B line selection mode
      await tester.tap(find.byKey(const ValueKey('lyrics_ab_toggle_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Tap start line (A)'), findsOneWidget);

      // Tap line 1 (12000ms) as start A
      await tester.tap(find.byKey(const ValueKey('lyric_line_1')));
      await tester.pumpAndSettle();
      expect(find.text('Tap end line (B)'), findsOneWidget);
      expect(find.byKey(const ValueKey('lyric_ab_pill_a_1')), findsOneWidget);

      // Tap line 2 (20000ms; next line is 32000ms) as end B
      await tester.tap(find.byKey(const ValueKey('lyric_line_2')));
      await tester.pumpAndSettle();

      expect(capturedRange, (start: 12000, end: 32000));
      expect(find.byKey(const ValueKey('lyric_ab_pill_a_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('lyric_ab_pill_b_2')), findsOneWidget);
      expect(find.text('Looping lines 2–3'), findsOneWidget);

      // Clear A-B
      await tester.tap(find.byKey(const ValueKey('lyrics_ab_clear_btn')));
      await tester.pumpAndSettle();
      expect(clearCount, 1);
      expect(find.byKey(const ValueKey('lyrics_ab_clear_btn')), findsNothing);
    });

    testWidgets('editor mode supports raw edit, Tap-to-Sync Stamp Now, and saving',
        (tester) async {
      final bridge = _FakeLyricsBridge(
        readResult: const AudioLyricsReadResult(
          found: true,
          text: 'Line alpha\nLine beta',
          source: 'sidecar_txt',
        ),
      );
      var playbackMs = 4500;

      await tester.pumpWidget(
        _wrapApp(
          bridge: bridge,
          child: AudioLyricsSheet(
            track: _sampleTrack,
            getPositionMs: () => playbackMs,
            onSeekMs: (_) {},
            onSetAbRepeatRange: (_, _) {},
            onClearAbRepeat: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Plain text badge visible initially
      expect(find.text('Plain text'), findsOneWidget);

      // Switch font size to Large
      await tester.tap(find.byKey(const ValueKey('lyrics_font_l')));
      await tester.pump();

      // Enter Editor mode
      await tester.tap(find.byKey(const ValueKey('lyrics_toggle_edit_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lyrics_raw_textfield')), findsOneWidget);

      // Switch to Tap-to-Sync sub-mode
      await tester.tap(find.text('Stamp Now'));
      await tester.pumpAndSettle();

      // Stamp line 0 at 4500ms -> cursor advances to line 1
      await tester.tap(find.byKey(const ValueKey('lyrics_stamp_now_btn')));
      await tester.pump();
      expect(find.textContaining('[00:04.50]'), findsWidgets);

      // Advance playback clock to 11250ms and stamp line 1
      playbackMs = 11250;
      await tester.pump(const Duration(milliseconds: 260));
      await tester.tap(find.byKey(const ValueKey('lyrics_stamp_now_btn')));
      await tester.pump();
      expect(find.textContaining('[00:11.25]'), findsWidgets);

      // Save lyrics (returns to Viewer mode as Synced .lrc!)
      await tester.tap(find.byKey(const ValueKey('lyrics_save_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Synced .lrc'), findsOneWidget);
      expect(find.text('Line alpha'), findsOneWidget);
      expect(find.text('Line beta'), findsOneWidget);
    });

    testWidgets(
        'Tap-to-Sync preserves LRC headers, supports Rewind 5s, and surfaces sidecar export failure',
        (tester) async {
      final bridge = _FakeLyricsBridge(
        readResult: const AudioLyricsReadResult(
          found: true,
          text: '[ti:Midnight Jazz]\n[ar:Studio Sessions]\n[offset:+150]\n[00:05.00]First line\n[00:10.00]Second line',
          source: 'embedded',
        ),
      )..writeResult = const SidecarLyricsWriteResult(
          success: false,
          writtenToFile: false,
          error: 'read_only',
        );
      final sought = <int>[];
      const playbackMs = 8000;

      await tester.pumpWidget(
        _wrapApp(
          bridge: bridge,
          child: AudioLyricsSheet(
            track: _sampleTrack,
            getPositionMs: () => playbackMs,
            onSeekMs: sought.add,
            onSetAbRepeatRange: (_, _) {},
            onClearAbRepeat: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('lyrics_toggle_edit_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stamp Now'));
      await tester.pumpAndSettle();

      // Rewind 5s button seeks backward by 5000ms
      await tester.tap(find.byKey(const ValueKey('lyrics_sync_rewind_btn')));
      await tester.pump();
      expect(sought, [3000]);

      // Stamp line 0 and verify LRC metadata headers are preserved in saved output
      await tester.tap(find.byKey(const ValueKey('lyrics_stamp_now_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('lyrics_save_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(bridge.lastWrittenContent, contains('[ti:Midnight Jazz]'));
      expect(bridge.lastWrittenContent, contains('[ar:Studio Sessions]'));
      expect(bridge.lastWrittenContent, contains('[offset:+150]'));
      // Honest failure notice shown when sidecar export returns writtenToFile == false
      expect(
        find.text('Saved in app — could not write .lrc file to storage'),
        findsOneWidget,
      );
      // Let top toast auto-dismiss cleanly before test teardown
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
    });

    testWidgets('renders cleanly in Arabic RTL locale without overflow',
        (tester) async {
      final bridge = _FakeLyricsBridge(
        readResult: const AudioLyricsReadResult(
          found: true,
          text: '[00:01.00]السطر الأول\n[00:06.00]السطر الثاني',
          source: 'embedded',
        ),
      );

      await tester.pumpWidget(
        _wrapApp(
          bridge: bridge,
          locale: const Locale('ar'),
          child: AudioLyricsSheet(
            track: _sampleTrack,
            getPositionMs: () => 2000,
            onSeekMs: (_) {},
            onSetAbRepeatRange: (_, _) {},
            onClearAbRepeat: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('السطر الأول'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders active A-B chips overflow-free at 390x844 (EN & AR)',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final bridge = _FakeLyricsBridge(
        readResult: const AudioLyricsReadResult(
          found: true,
          text: _sampleSyncedLrc,
          source: 'embedded',
        ),
      );

      for (final locale in const [Locale('en'), Locale('ar')]) {
        await tester.pumpWidget(
          _wrapApp(
            bridge: bridge,
            locale: locale,
            child: AudioLyricsSheet(
              track: _sampleTrack,
              getPositionMs: () => 12000,
              onSeekMs: (_) {},
              onSetAbRepeatRange: (_, _) {},
              onClearAbRepeat: () {},
              activeAbStartMs: 12000,
              activeAbEndMs: 32000,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('lyrics_ab_clear_btn')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
