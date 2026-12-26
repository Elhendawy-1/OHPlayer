import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/ui/player/playback_stats_sheet.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/settings/action_bar_customizer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('L1: PlaybackTelemetry.parseCacheSizeKb parses real mpv JSON safely', () {
    expect(PlaybackTelemetry.parseCacheSizeKb('{"fw-bytes": 2097152}'), 2048);
    expect(PlaybackTelemetry.parseCacheSizeKb('{"total-bytes": 524288}'), 512);
    expect(PlaybackTelemetry.parseCacheSizeKb('{"cache-bytes": 102400}'), 100);
    expect(PlaybackTelemetry.parseCacheSizeKb('not-json'), 0);
    expect(PlaybackTelemetry.parseCacheSizeKb(''), 0);
    expect(PlaybackTelemetry.parseCacheSizeKb(null), 0);
  });

  testWidgets('L2: PlaybackStatsSheet separates videoFps from display refreshRateHz', (tester) async {
    await tester.pumpWidget(
      _wrapL10n(
        Stack(
          children: [
            PlaybackStatsSheet(
              telemetry: const PlaybackTelemetry(
                videoFps: 24,
                refreshRateHz: 120,
                droppedFrames: 2,
                cacheSizeKb: 2048,
              ),
              forceSdr: false,
              nightVisualFilter: false,
              onToggleForceSdr: (_) {},
              onToggleNightFilter: (_) {},
              onDismiss: () {},
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('24 fps · 120 Hz'), findsOneWidget);
    expect(find.textContaining('2048 KB'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('L3: Quick tips skip-range matches 1-300s in EN and AR', (tester) async {
    await tester.pumpWidget(
      _wrapL10n(
        Builder(
          builder: (ctx) => Text(AppLocalizations.of(ctx)!.tips2),
        ),
        locale: const Locale('en'),
      ),
    );
    expect(find.textContaining('1–300s'), findsOneWidget);

    await tester.pumpWidget(
      _wrapL10n(
        Builder(
          builder: (ctx) => Text(AppLocalizations.of(ctx)!.tips2),
        ),
        locale: const Locale('ar'),
      ),
    );
    expect(find.textContaining('من 1 إلى 300 ثانية'), findsOneWidget);
  });

  testWidgets('L5: ActionBarCustomizerScreen preview uses Wrap with zero overflow on narrow width', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrapL10n(
        ActionBarCustomizerScreen(onBack: () {}),
        locale: const Locale('ar'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(Wrap), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
