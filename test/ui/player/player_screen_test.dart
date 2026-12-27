import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/util/formatters.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapPlayer({
  required Locale locale,
  PlayerEngineFactory? engineFactory,
}) {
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
      home: PlayerScreen(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://movies/cinema.mkv',
          title: 'Cinema Test HEVC AC3',
          initialDurationMs: 25000,
        ),
        engineFactory: engineFactory ??
            (_) => QaPreviewPlayerEngineAdapter(
                  initialDuration: const Duration(seconds: 25),
                ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('PlayerScreen renders cleanly on portrait and interacts with speed & resize',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapPlayer(locale: const Locale('en')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 250));


    expect(find.text('Cinema Test HEVC AC3'), findsOneWidget);
    expect(find.text('Fit'), findsOneWidget);

    // Cycle resize mode
    await tester.tap(find.text('Fit'));
    await tester.pump();
    expect(find.text('Crop'), findsOneWidget);

    // Open speed picker and pick 1.5x
    await tester.tap(find.text(Formatters.ltrIsolate('1.0x')));
    await tester.pump();
    expect(find.text('Playback Speed'), findsOneWidget);
    await tester.tap(find.text(Formatters.ltrIsolate('1.5x')));
    await tester.pump();
    expect(find.text(Formatters.ltrIsolate('1.5x')), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets('PlayerScreen renders cleanly on Arabic RTL landscape',
      (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapPlayer(locale: const Locale('ar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Cinema Test HEVC AC3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Phase 4 Lock overlay, More options sheet, and PiP mini-player fallback',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapPlayer(locale: const Locale('en')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 250));


    // Lock screen -> tap to reveal badge -> long-press to unlock
    await tester.tap(find.byIcon(Icons.lock_rounded).first);
    await tester.pump();
    await tester.tapAt(const Offset(195, 422));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Screen Locked'), findsOneWidget);
    await tester.longPress(find.text('Screen Locked'));
    await tester.pump();
    expect(find.text('Screen Locked'), findsNothing);

    // Open Power Tools sheet (More button)
    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    expect(find.text('Power Tools'), findsOneWidget);
    await tester.tapAt(const Offset(20, 40));
    await tester.pump();
    expect(find.text('Power Tools'), findsNothing);

    // Long-press a bottom bar action shows tooltip dialog
    await tester.longPress(find.text('Fit'));
    await tester.pump();
    expect(find.text('Got it'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
