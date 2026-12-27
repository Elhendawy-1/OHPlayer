import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_data_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/ui/folders/folders_screen.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_overlays.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:oh_player/ui/player/power_tools_sheet.dart';
import 'package:oh_player/ui/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingEngineAdapter extends QaPreviewPlayerEngineAdapter {
  _RecordingEngineAdapter({super.initialDuration});

  final List<Duration> seeks = [];
  final _posCtrl = StreamController<Duration>.broadcast();

  @override
  Stream<Duration> get positionStream => _posCtrl.stream;

  void emitPosition(Duration d) => _posCtrl.add(d);

  @override
  Future<void> seek(Duration position) async {
    seeks.add(position);
    await super.seek(position);
  }

  @override
  Future<void> dispose() async {
    await _posCtrl.close();
    await super.dispose();
  }
}

class _FakeBridge extends OHPlatformBridge {
  final Map<String, Map<String, dynamic>> createdFolders = {};
  List<Map<String, dynamic>> videos = [];

  @override
  Stream<Map<String, dynamic>> get events =>
      const Stream<Map<String, dynamic>>.empty();

  @override
  Future<bool> isAndroidEmulator() async => false;

  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<void> setSecureScreen(bool enabled) async {}

  @override
  Future<void> setKidsLock(bool enabled) async {}

  @override
  Future<void> setHdrMode({required bool forceSdr}) async {}

  @override
  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {}

  @override
  Future<void> updateNowPlaying({
    required String title,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
  }) async {}

  @override
  Future<List<Map<String, dynamic>>> getTargetFolders() async =>
      createdFolders.values.toList();

  @override
  Future<Map<String, dynamic>?> createVideoFolder({
    required String parentPath,
    required String folderName,
  }) async {
    final path = '/storage/emulated/0/Movies/$folderName';
    final map = {
      'path': path,
      'displayName': folderName,
      'relativePath': 'Movies/$folderName',
      'videoCount': 0,
    };
    createdFolders[path] = map;
    return map;
  }
}

Widget _wrap({
  required Widget child,
  Locale locale = const Locale('en'),
  OHPlatformBridge? bridge,
  OHDataStore? store,
}) {
  return ProviderScope(
    overrides: [
      if (bridge != null) platformBridgeProvider.overrideWithValue(bridge),
      if (store != null) dataStoreProvider.overrideWithValue(store),
    ],
    child: MaterialApp(
      locale: locale,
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

  testWidgets('Single-tap on CinemaSeekBar jumps straight to target in 1 tap',
      (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final engine = _RecordingEngineAdapter(
      initialDuration: const Duration(minutes: 100),
    );

    await tester.pumpWidget(
      _wrap(
        bridge: _FakeBridge(),
        store: InMemoryOHStore(),
        child: PlayerScreen(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://movie/single_tap.mp4',
            title: 'Single Tap Test',
            initialDurationMs: 6000000,
          ),
          platformBridge: _FakeBridge(),
          hardwareController: NoopSystemHardwareController(),
          engineFactory: (_) => engine,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 250));
    final seekBar = find.byKey(const Key('cinema_seek_bar'));
    expect(seekBar, findsOneWidget);

    // Single tap right in the middle -> jumps straight to ~50:00 (3,000,000 ms)
    final center = tester.getCenter(seekBar);
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 200));

    expect(engine.seeks.length, 1);
    expect(engine.seeks.first.inMilliseconds, inInclusiveRange(2850000, 3150000));
    expect(find.byType(SeekbarThumbnailPreviewCard), findsNothing);

    // Horizontal drag scrubs with preview card and commits 2nd seek on release
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SeekbarThumbnailPreviewCard), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SeekbarThumbnailPreviewCard), findsNothing);
    expect(engine.seeks.length, 2);
    expect(tester.takeException(), isNull);
  });

  test('PlayerController stale-position guard ignores pre-seek emissions',
      () async {
    final engine = _RecordingEngineAdapter(
      initialDuration: const Duration(minutes: 60),
    );
    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://movie/guard.mp4',
        title: 'Guard Test',
        initialDurationMs: 3600000,
      ),
      dataStore: InMemoryOHStore(),
      preferencesNotifier: UserPreferencesNotifier(),
      initialPreferences: const UserPreferences(),
      platformBridge: _FakeBridge(),
      hardwareController: NoopSystemHardwareController(),
      engineFactory: (_) => engine,
    );
    addTearDown(ctrl.dispose);

    await ctrl.init();
    await ctrl.seekTo(1800000);
    expect(ctrl.state.positionMs, 1800000);

    // Stale emission from before the seek must be ignored
    engine.emitPosition(const Duration(seconds: 5));
    await Future<void>.delayed(Duration.zero);
    expect(ctrl.state.positionMs, 1800000);

    // Emission near target arrives and clears guard
    engine.emitPosition(const Duration(milliseconds: 1800200));
    await Future<void>.delayed(Duration.zero);
    expect(ctrl.state.positionMs, 1800200);
  });

  testWidgets('FoldersScreen removes heart emoji and supports empty folders',
      (tester) async {
    final bridge = _FakeBridge();
    final store = InMemoryOHStore();

    await tester.pumpWidget(
      _wrap(
        locale: const Locale('ar'),
        bridge: bridge,
        store: store,
        child: FoldersScreen(onOpenVault: () {}, onOpenPlaylists: () {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('♥'), findsNothing);
    expect(find.text('مجلد جديد'), findsOneWidget);

    // Create empty folder via dialog
    await tester.tap(find.text('مجلد جديد'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'رحلة');
    await tester.tap(find.widgetWithText(ElevatedButton, 'مجلد جديد'));
    await tester.pumpAndSettle();

    // Opened inside newly created empty folder with Add Videos button
    expect(find.text('رحلة'), findsOneWidget);
    expect(find.text('إضافة فيديوهات'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SettingsScreen renders 3x3 OLED theme showcase cleanly at 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final locale in const [Locale('en'), Locale('ar')]) {
      await tester.pumpWidget(
        _wrap(
          locale: locale,
          bridge: _FakeBridge(),
          store: InMemoryOHStore(),
          child: SettingsScreen(
            onOpenActionBarCustomizer: () {},
            onShowQuickTips: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('PowerToolsSheet renders descriptions cleanly in EN & AR',
      (tester) async {
    for (final cfg in const [
      (size: Size(360, 800), locale: Locale('en')),
      (size: Size(360, 800), locale: Locale('ar')),
      (size: Size(844, 390), locale: Locale('ar')),
    ]) {
      tester.view.physicalSize = cfg.size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        _wrap(
          locale: cfg.locale,
          child: Stack(
            children: [
              PowerToolsSheet(
                activeTab: 0,
                state: const PlayerUiState(title: 'Demo', contentUri: 'qa://1'),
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
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
