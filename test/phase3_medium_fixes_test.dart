import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/player_action_config.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/util/formatters.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/player/playback_stats_sheet.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/power_tools_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SecureTrackingBridge extends OHPlatformBridge {
  final List<bool> secureCalls = [];

  @override
  Future<void> setSecureScreen(bool enabled) async {
    secureCalls.add(enabled);
  }
}

Widget _wrapL10n(Widget child, {Locale locale = const Locale('en')}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: Stack(children: [child])),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('M11: secure screen uses reference-counted tokens', () async {
    final bridge = _SecureTrackingBridge();
    expect(bridge.activeSecureScreenTokenCount, 0);

    await bridge.acquireSecureScreen('private_vault');
    expect(bridge.secureCalls, [true]);
    expect(bridge.activeSecureScreenTokenCount, 1);

    await bridge.acquireSecureScreen('vault_player_1');
    expect(bridge.secureCalls, [true]);
    expect(bridge.activeSecureScreenTokenCount, 2);

    await bridge.releaseSecureScreen('vault_player_1');
    expect(bridge.secureCalls, [true]);
    expect(bridge.activeSecureScreenTokenCount, 1);

    await bridge.releaseSecureScreen('private_vault');
    expect(bridge.secureCalls, [true, false]);
    expect(bridge.activeSecureScreenTokenCount, 0);
  });

  test('M7: Formatters.formatClockTime & formatEndsAt stay consistent in 12h and 24h', () {
    final now = DateTime(2026, 12, 24, 1, 47);
    expect(Formatters.formatClockTime(now, use24Hour: true), '01:47');
    expect(
      Formatters.formatEndsAt(now, const Duration(minutes: 1), use24Hour: true),
      '01:48',
    );
    expect(Formatters.formatClockTime(now, use24Hour: false), '1:47 AM');
    expect(
      Formatters.formatEndsAt(now, const Duration(minutes: 1), use24Hour: false),
      '1:48 AM',
    );
  });

  testWidgets('M8 & M10: PowerToolsSheet shows overflow buttons and localizes screenshot status in AR', (tester) async {
    const st = PlayerUiState(
      title: 'Test',
      contentUri: 'qa://movies/test.mp4',
      lastScreenshotFeedback: ScreenshotFeedback.saved,
      zoomScale: 1.5,
    );

    await tester.pumpWidget(
      _wrapL10n(
        PowerToolsSheet(
          activeTab: 0,
          state: st,
          visibleBarButtons: const [
            PlayerActionButton.lock,
            PlayerActionButton.subtitles,
            PlayerActionButton.audioFx,
            PlayerActionButton.speed,
          ],
          onSelectTab: (_) {},
          onCycleDecoderMode: () {},
          onToggleNightFilter: () {},
          onToggleMute: () {},
          onEnterBackgroundAudio: () {},
          onEnableKidsLock: () {},
          onSetPointA: () {},
          onSetPointB: () {},
          onClearAbRepeat: () {},
          onSetSleepMinutes: (_) {},
          onSetSleepEndOfVideo: () {},
          onClearSleepTimer: () {},
          onToggleSleepFadeOut: (_) {},
          onSetFlipMode: (_) {},
          onCaptureScreenshot: () {},
          onExportClip: (_, _) {},
          onOpenStats: () {},
          onAddBookmark: (_, _) {},
          onRenameBookmark: (_, _) {},
          onDeleteBookmark: (_) {},
          onSeekTo: (_) {},
          onDismiss: () {},
          onTriggerAction: (_) {},
          onResetZoom: () {},
        ),
        locale: const Locale('ar'),
      ),
    );
    await tester.pump();
    // Screenshot feedback is localized in Arabic
    expect(find.text('تم الحفظ في ألبوم OH Player'), findsOneWidget);
    // Overflow action (Resize / احتواء) appears in Quick Options since not in visibleBarButtons
    expect(find.text('احتواء'), findsOneWidget);
    // Zoom reset uses localized Arabic label
    expect(find.textContaining('إعادة ضبط'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('M8: PlaybackStatsSheet localizes dropped frames label in AR', (tester) async {
    await tester.pumpWidget(
      _wrapL10n(
        PlaybackStatsSheet(
          telemetry: const PlaybackTelemetry(
            refreshRateHz: 120,
            droppedFrames: 3,
          ),
          forceSdr: false,
          nightVisualFilter: false,
          onToggleForceSdr: (_) {},
          onToggleNightFilter: (_) {},
          onDismiss: () {},
        ),
        locale: const Locale('ar'),
      ),
    );
    await tester.pump();
    expect(find.textContaining('3 ساقط'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
