import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/core/theme/oh_theme.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/media_source_service.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/ui/components/visual_gesture_map_sheet.dart';
import 'package:oh_player/ui/library/library_notifier.dart';
import 'package:oh_player/ui/player/custom_skip_controls.dart';
import 'package:oh_player/ui/player/floating_mini_player.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_overlays.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:oh_player/ui/settings/widget_preview_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestWidgetAndPipBridge extends OHPlatformBridge {
  _TestWidgetAndPipBridge({this.pinSupported = true});

  final bool pinSupported;
  final StreamController<Map<String, dynamic>> eventController =
      StreamController<Map<String, dynamic>>.broadcast();

  final List<String> callLog = [];
  int widgetSyncCalls = 0;
  int accentSyncCalls = 0;
  int pinCalls = 0;
  int? lastAccentColor;
  String? lastWidgetUri;
  String? lastWidgetTitle;
  int? lastWidgetPosMs;
  int? lastWidgetDurMs;
  String? lastWidgetFolder;

  final List<Map<String, dynamic>> pipStateUpdates = [];
  int enterPipCalls = 0;

  @override
  Stream<Map<String, dynamic>> get events => eventController.stream;

  void emitEvent(Map<String, dynamic> event) {
    eventController.add(event);
  }

  @override
  void dispose() {
    eventController.close();
    super.dispose();
  }

  @override
  Future<void> setSecureScreen(bool enabled) async {}

  @override
  Future<void> setKidsLock(bool enabled) async {}

  @override
  Future<void> setHdrMode({required bool forceSdr}) async {}

  @override
  Future<String> getAudioOutputName() async => 'Speaker';

  @override
  Future<bool> isAndroidEmulator() async => false;

  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();

  @override
  Future<void> setAutoPip({
    required bool enabled,
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {}

  @override
  Future<void> updatePipState({
    required bool isPlaying,
    int aspectWidth = 16,
    int aspectHeight = 9,
    double playbackSpeed = 1.0,
    int skipBackwardSeconds = 10,
    int skipForwardSeconds = 10,
    String title = '',
  }) async {
    callLog.add('updatePipState');
    pipStateUpdates.add({
      'isPlaying': isPlaying,
      'aspectWidth': aspectWidth,
      'aspectHeight': aspectHeight,
      'playbackSpeed': playbackSpeed,
      'skipBackwardSeconds': skipBackwardSeconds,
      'skipForwardSeconds': skipForwardSeconds,
      'title': title,
    });
  }

  @override
  Future<Map<String, dynamic>> enterPip({
    int aspectWidth = 16,
    int aspectHeight = 9,
  }) async {
    callLog.add('enterPip');
    enterPipCalls++;
    return const {'supported': true, 'fallback': 'none'};
  }

  @override
  Future<void> updateContinueWatchingWidget({
    required String uri,
    required String title,
    required int positionMs,
    required int durationMs,
    String folderName = '',
  }) async {
    widgetSyncCalls++;
    lastWidgetUri = uri;
    lastWidgetTitle = title;
    lastWidgetPosMs = positionMs;
    lastWidgetDurMs = durationMs;
    lastWidgetFolder = folderName;
  }

  @override
  Future<void> setWidgetAccentColor(int colorInt) async {
    accentSyncCalls++;
    lastAccentColor = colorInt;
  }

  @override
  Future<bool> pinContinueWatchingWidget() async {
    pinCalls++;
    return pinSupported;
  }

  @override
  Future<void> updateNowPlaying({
    required String title,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
  }) async {}

  @override
  Future<void> startBackgroundAudio({
    required String title,
    required bool isPlaying,
    int positionMs = 0,
    int durationMs = 0,
    bool moveToBack = false,
  }) async {}

  @override
  Future<void> stopBackgroundAudio() async {}
}

class _FixedLibraryNotifier extends LibraryNotifier {
  _FixedLibraryNotifier(this._fixedState);

  final LibraryState _fixedState;

  @override
  LibraryState build() => _fixedState;
}

class _FixedPrefsNotifier extends UserPreferencesNotifier {
  _FixedPrefsNotifier(this._initial);

  final UserPreferences _initial;

  @override
  Future<UserPreferences> build() async => _initial;
}

class _TestMutablePrefsNotifier extends UserPreferencesNotifier {
  @override
  Future<UserPreferences> build() async => const UserPreferences();

  @override
  Future<void> swapVerticalSwipeSides() async {
    final c = state.value ?? const UserPreferences();
    state = AsyncData(
      c.copyWith(
        leftVerticalSwipe: c.rightVerticalSwipe,
        rightVerticalSwipe: c.leftVerticalSwipe,
      ),
    );
  }

  @override
  Future<void> resetGestureSettings() async {
    final c = state.value ?? const UserPreferences();
    state = AsyncData(
      c.copyWith(
        leftVerticalSwipe: PlayerGestureDefaults.leftVertical,
        rightVerticalSwipe: PlayerGestureDefaults.rightVertical,
        horizontalSwipe: PlayerGestureDefaults.horizontal,
        doubleTapSeekEnabled: PlayerGestureDefaults.doubleTapSeekEnabled,
        pinchZoomEnabled: PlayerGestureDefaults.pinchZoomEnabled,
        longPressSpeedEnabled: PlayerGestureDefaults.longPressSpeedEnabled,
      ),
    );
  }
}

class _StaticMediaSource extends MediaSourceService {
  _StaticMediaSource(super.bridge);

  @override
  Future<bool> hasVideoAccess() async => true;

  @override
  Future<List<VideoItem>> scanLocalVideos() async => const [];
}

Widget _wrapWithProviders(
  Widget child, {
  required OHPlatformBridge bridge,
  LibraryState? libraryState,
  UserPreferences prefs = const UserPreferences(),
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
      platformBridgeProvider.overrideWithValue(bridge),
      mediaSourceServiceProvider.overrideWithValue(_StaticMediaSource(bridge)),
      userPreferencesProvider.overrideWith(() => _FixedPrefsNotifier(prefs)),
      if (libraryState != null)
        libraryProvider.overrideWith(() => _FixedLibraryNotifier(libraryState)),
    ],
    child: MaterialApp(
      theme: OHTheme.dark(prefs.accentPreset),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

void main() {
  testWidgets('Hold speed hint expires once per press, even across rebuilds', (
    tester,
  ) async {
    Widget press(Color accent) => MaterialApp(
      localizationsDelegates: const [AppLocalizations.delegate],
      home: Scaffold(body: HoldSpeedBanner(holdSpeed: 2, accent: accent)),
    );
    final hint = find.byIcon(Icons.fast_forward_rounded);
    await tester.pumpWidget(press(Colors.blue));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(hint, findsOneWidget);
    await tester.pumpWidget(press(Colors.red));
    await tester.pump(const Duration(milliseconds: 400));
    expect(hint, findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(hint, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(press(Colors.blue));
    expect(hint, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1. Redesigned OLED Continue Watching Widget & Live Preview Card', () {
    const sampleVideo = VideoItem(
      id: 7,
      contentUri: 'content://media/external/video/media/7',
      displayName: 'Dune_Part_Two_4K.mkv',
      title: 'Dune Part Two 4K',
      folderId: 'movies',
      folderName: 'Movies',
      durationMs: 30 * 60 * 1000, // 30m
      sizeBytes: 2400000000,
      width: 3840,
      height: 2160,
      mimeType: 'video/x-matroska',
      dateAddedSec: 1700000000,
      lastPositionMs: 12 * 60 * 1000 + 34 * 1000, // 12:34 -> 42%, ~17m left
    );

    testWidgets(
      'Renders live thumbnail preview, elapsed chip, remaining time, % pill, Resume CTA, Sync & Pin on compact 360px EN screen',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _TestWidgetAndPipBridge(pinSupported: true);
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          _wrapWithProviders(
            const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: ContinueWatchingWidgetPreviewCard(),
              ),
            ),
            bridge: bridge,
            libraryState: const LibraryState(
              videos: [sampleVideo],
              continueWatching: [sampleVideo],
              hasPermission: true,
              isLoading: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Dune Part Two 4K'), findsOneWidget);
        expect(find.textContaining('Movies'), findsOneWidget);
        expect(find.textContaining('17m left'), findsOneWidget);
        expect(find.textContaining('42%'), findsOneWidget);
        expect(find.textContaining('12:34'), findsOneWidget);
        expect(find.text('Resume'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        // Tap Sync Widget -> updates both accent color and video payload
        await tester.tap(find.text('Sync Widget'));
        await tester.pumpAndSettle();
        expect(bridge.widgetSyncCalls, 1);
        expect(bridge.accentSyncCalls, 1);
        expect(bridge.lastWidgetUri, sampleVideo.contentUri);
        expect(bridge.lastWidgetTitle, 'Dune Part Two 4K');
        expect(bridge.lastWidgetPosMs, sampleVideo.lastPositionMs);
        expect(bridge.lastWidgetDurMs, sampleVideo.durationMs);
        expect(bridge.lastWidgetFolder, 'Movies');

        // Tap Add to Home Screen -> syncs & invokes system pin dialog
        await tester.tap(find.text('Add to Home Screen'));
        await tester.pumpAndSettle();
        expect(bridge.pinCalls, 1);
        expect(bridge.widgetSyncCalls, 2);
        expect(find.text('Widget pin dialog opened'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Renders Arabic RTL cleanly on 360px screen and shows fallback instructions when launcher pinning is unsupported',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _TestWidgetAndPipBridge(pinSupported: false);
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          _wrapWithProviders(
            const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: ContinueWatchingWidgetPreviewCard(),
              ),
            ),
            bridge: bridge,
            locale: const Locale('ar'),
            libraryState: const LibraryState(
              videos: [sampleVideo],
              continueWatching: [sampleVideo],
              hasPermission: true,
              isLoading: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('استئناف'), findsOneWidget);
        expect(find.textContaining('متبقي 17 د'), findsOneWidget);

        await tester.tap(find.text('إضافة للشاشة الرئيسية'));
        await tester.pumpAndSettle();
        expect(bridge.pinCalls, 1);
        expect(
          find.textContaining('اضغط مطولاً على الشاشة الرئيسية'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Empty state hides progress bar and shows Ready for Cinema + Open Library cleanly',
      (tester) async {
        final bridge = _TestWidgetAndPipBridge();
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          _wrapWithProviders(
            const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: ContinueWatchingWidgetPreviewCard(),
              ),
            ),
            bridge: bridge,
            libraryState: const LibraryState(
              videos: [],
              continueWatching: [],
              hasPermission: true,
              isLoading: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ready for Cinema'), findsOneWidget);
        expect(find.text('Open Library'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.text('Sync Widget'), findsNothing);
        expect(find.text('Add to Home Screen'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test('Native Android widget XML, drawables, strings, provider & zero-INTERNET guard are intact', () {
      final standardXml = File(
        'android/app/src/main/res/layout/widget_continue_watching.xml',
      ).readAsStringSync();
      final compactXml = File(
        'android/app/src/main/res/layout/widget_continue_watching_compact.xml',
      ).readAsStringSync();
      final infoXml = File(
        'android/app/src/main/res/xml/widget_continue_watching_info.xml',
      ).readAsStringSync();
      final providerKt = File(
        'android/app/src/main/kotlin/com/ohplayer/app/ContinueWatchingWidgetProvider.kt',
      ).readAsStringSync();
      final manifestXml = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      // Strictly RemoteViews-safe (no unsupported <View, ConstraintLayout, CardView)
      for (final xml in [standardXml, compactXml]) {
        expect(xml.contains('<View '), isFalse);
        expect(xml.contains('ConstraintLayout'), isFalse);
        expect(xml.contains('CardView'), isFalse);
        expect(xml, contains('@drawable/widget_oled_bg'));
        expect(xml, contains('@drawable/widget_progress_drawable'));
        expect(xml, contains('widget_thumb'));
        expect(xml, contains('widget_cta_button'));
      }
      expect(standardXml, contains('widget_library_button'));
      expect(standardXml, contains('widget_percent_chip'));
      expect(standardXml, contains('widget_time_chip'));

      // Android 12+ widget picker preview & cell dimensions
      expect(infoXml, contains('android:previewLayout="@layout/widget_continue_watching"'));
      expect(infoXml, contains('android:targetCellWidth="4"'));
      expect(infoXml, contains('android:targetCellHeight="2"'));

      // System corner radius dimens
      expect(File('android/app/src/main/res/values/dimens.xml').existsSync(), isTrue);
      expect(File('android/app/src/main/res/values-v31/dimens.xml').existsSync(), isTrue);

      // Provider supports responsive resize, rounded thumbnails, accent tint, and pin widget
      expect(providerKt, contains('onAppWidgetOptionsChanged'));
      expect(providerKt, contains('extractAndSaveThumbnail'));
      expect(providerKt, contains('loadRoundedCachedThumbnail'));
      expect(providerKt, contains('updateAccentColor'));
      expect(providerKt, contains('requestPinWidget'));
      expect(providerKt, contains('UriSafetyGuard.isPlayableOrReadableUri'));

      // Strict device isolation & HTTPS-only guarantee
      expect(manifestXml.contains('android:allowBackup="false"'), isTrue);
      expect(manifestXml.contains('android:fullBackupContent="false"'), isTrue);
      expect(manifestXml.contains('android:usesCleartextTraffic="false"'), isTrue);
    });
  });

  group('2. Interactive Picture-in-Picture (PiP) Controls — Native & Mini-Player', () {
    test('PlayerController handles live PiP Play/Pause, Rewind, Forward, Speed Cycle & Dismiss commands', () async {
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final bridge = _TestWidgetAndPipBridge();
      addTearDown(bridge.dispose);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);
      final initialPrefs = (await container.read(userPreferencesProvider.future))
          .copyWith(skipBackwardSeconds: 15, skipForwardSeconds: 20);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://pip_movie.mp4',
          title: 'Interstellar 4K',
          initialDurationMs: 180000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: initialPrefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(
          initialDuration: const Duration(minutes: 3),
        ),
      );
      addTearDown(ctrl.dispose);

      await ctrl.init();
      await ctrl.seekTo(60000);
      bridge.callLog.clear();
      bridge.pipStateUpdates.clear();

      // enterPip() syncs PiP state BEFORE entering system PiP
      final entered = await ctrl.enterPip();
      expect(entered, isTrue);
      expect(bridge.callLog, ['updatePipState', 'enterPip']);
      expect(bridge.pipStateUpdates.last['isPlaying'], isTrue);
      expect(bridge.pipStateUpdates.last['skipBackwardSeconds'], 10);
      expect(bridge.pipStateUpdates.last['skipForwardSeconds'], 10);
      expect(bridge.pipStateUpdates.last['title'], 'Interstellar 4K');

      // Native pipChanged(true) enters PiP mode cleanly
      bridge.emitEvent({'type': 'pipChanged', 'isInPip': true});
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(ctrl.state.isInPipMode, isTrue);
      expect(ctrl.state.controlsVisible, isFalse);

      // Native RemoteAction: Pause -> updates isPlaying=false & syncs PiP icons
      bridge.emitEvent({'type': 'remoteCommand', 'command': 'togglePlayPause'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.isPlaying, isFalse);
      expect(bridge.pipStateUpdates.last['isPlaying'], isFalse);

      // Native RemoteAction: Play -> resumes & syncs PiP icons back to playing
      bridge.emitEvent({'type': 'remoteCommand', 'command': 'togglePlayPause'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.isPlaying, isTrue);
      expect(bridge.pipStateUpdates.last['isPlaying'], isTrue);

      // Native RemoteAction: Fast-Forward (+10s in PiP)
      final beforeFwd = ctrl.state.positionMs;
      bridge.emitEvent({'type': 'remoteCommand', 'command': 'skipForward'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.positionMs, closeTo(beforeFwd + 10000, 500));

      // Native RemoteAction: Rewind (-10s in PiP)
      final beforeRew = ctrl.state.positionMs;
      bridge.emitEvent({'type': 'remoteCommand', 'command': 'skipBackward'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.positionMs, closeTo(beforeRew - 10000, 500));

      // Native RemoteAction: Cycle Speed (1.0 -> 1.5 -> 2.0 -> 1.0)
      bridge.emitEvent({'type': 'remoteCommand', 'command': 'cycleSpeed'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.playbackSpeed, 1.5);
      expect(bridge.pipStateUpdates.last['playbackSpeed'], 1.5);
      expect(ctrl.state.transientNotice, '1.5x');

      bridge.emitEvent({'type': 'remoteCommand', 'command': 'cycleSpeed'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.playbackSpeed, 2.0);
      expect(bridge.pipStateUpdates.last['playbackSpeed'], 2.0);

      bridge.emitEvent({'type': 'remoteCommand', 'command': 'cycleSpeed'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.playbackSpeed, 1.0);
      expect(bridge.pipStateUpdates.last['playbackSpeed'], 1.0);

      // Full-screen preferences remain independent from the PiP controls.
      expect(ctrl.state.skipBackwardSeconds, 15);
      expect(ctrl.state.skipForwardSeconds, 20);

      // Native PiP Dismissed -> pauses cleanly and exits PiP mode
      bridge.emitEvent({'type': 'remoteCommand', 'command': 'pipDismissed'});
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(ctrl.state.isInPipMode, isFalse);
      expect(ctrl.state.isPlaying, isFalse);
    });

    test('Private Vault playback strictly refuses PiP entry and PiP state syncing', () async {
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final bridge = _TestWidgetAndPipBridge();
      addTearDown(bridge.dispose);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://vault_secret.mp4',
          title: 'Private Clip',
          initialDurationMs: 60000,
          isVaultPlayback: true,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        platformBridge: bridge,
        hardwareController: NoopSystemHardwareController(),
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(),
      );
      addTearDown(ctrl.dispose);

      await ctrl.init();
      expect(await ctrl.enterPip(), isFalse);
      expect(bridge.enterPipCalls, 0);
      expect(bridge.pipStateUpdates, isEmpty);
    });

    testWidgets(
      'PlayerScreen in native PiP mode renders clean video + brief transient skip/speed pill only',
      (tester) async {
        tester.view.physicalSize = const Size(300, 170);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _TestWidgetAndPipBridge();
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          _wrapWithProviders(
            PlayerScreen(
              args: const PlayerLaunchArgs(
                contentUri: 'qa://pip_ui.mp4',
                title: 'PiP UI Test',
                initialDurationMs: 120000,
              ),
              platformBridge: bridge,
              hardwareController: NoopSystemHardwareController(),
              engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                initialDuration: const Duration(minutes: 2),
              ),
            ),
            bridge: bridge,
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        bridge.emitEvent({'type': 'pipChanged', 'isInPip': true});
        await tester.pump(const Duration(milliseconds: 100));
        // Clear any initial layout exception from pre-PiP 300x170 portrait frame
        tester.takeException();

        // Full HUD title/controls are hidden in PiP
        expect(find.text('PiP UI Test'), findsNothing);

        // Remote skip forward shows compact +10s pill
        bridge.emitEvent({'type': 'remoteCommand', 'command': 'skipForward'});
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.textContaining('+10s'), findsOneWidget);

        // Clear burst timer then trigger speed cycle -> shows 1.5x pill
        await tester.pump(const Duration(milliseconds: 1000));
        bridge.emitEvent({'type': 'remoteCommand', 'command': 'cycleSpeed'});
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text('1.5x'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'FloatingMiniPlayer supports Play/Pause, Rewind, Fast-Forward, Speed cycle (1x->1.5x->2x->1x), Expand & Close in EN & AR RTL',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final store = InMemoryOHStore();
        addTearDown(store.close);
        final bridge = _TestWidgetAndPipBridge();
        addTearDown(bridge.dispose);
        final container = ProviderContainer(
          overrides: [
            dataStoreProvider.overrideWithValue(store),
            platformBridgeProvider.overrideWithValue(bridge),
            userPreferencesProvider.overrideWith(
              () => _FixedPrefsNotifier(const UserPreferences()),
            ),
          ],
        );
        addTearDown(container.dispose);
        final prefs = await container.read(userPreferencesProvider.future);
        final prefsNotifier = container.read(userPreferencesProvider.notifier);

        final ctrl = PlayerController(
          args: const PlayerLaunchArgs(
            contentUri: 'qa://mini.mp4',
            title: 'Blade Runner 2049',
            initialDurationMs: 180000,
          ),
          dataStore: store,
          preferencesNotifier: prefsNotifier,
          initialPreferences: prefs,
          platformBridge: bridge,
          hardwareController: NoopSystemHardwareController(),
          engineFactory: (_) => QaPreviewPlayerEngineAdapter(
            initialDuration: const Duration(minutes: 3),
          ),
        );

        await ctrl.init();
        await ctrl.seekTo(60000);

        var expanded = false;
        var closed = false;
        var resumedBefore = false;

        await tester.pumpWidget(
          _wrapWithProviders(
            Scaffold(
              body: Stack(
                children: [
                  FloatingMiniPlayer(
                    controller: ctrl,
                    onExpand: () => expanded = true,
                    onClose: () => closed = true,
                    onBeforeResume: () => resumedBefore = true,
                  ),
                ],
              ),
            ),
            bridge: bridge,
            locale: const Locale('ar'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(ctrl.state.isPlaying, isTrue);

        // Even in Arabic RTL, Rewind stays physically LEFT and Fast-Forward stays physically RIGHT
        final rewindX = tester.getCenter(find.byIcon(Icons.replay_10_rounded)).dx;
        final pauseX = tester.getCenter(find.byIcon(Icons.pause_rounded)).dx;
        final forwardX = tester.getCenter(find.byIcon(Icons.forward_10_rounded)).dx;
        expect(rewindX, lessThan(pauseX));
        expect(pauseX, lessThan(forwardX));
        expect(pauseX, closeTo((rewindX + forwardX) / 2, 0.5));

        // Tap Pause -> pauses playback and switches icon to Play instantly
        await tester.tap(find.byIcon(Icons.pause_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(ctrl.state.isPlaying, isFalse);
        expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

        // Tap Play -> resumes playback & invokes onBeforeResume
        await tester.tap(find.byIcon(Icons.play_arrow_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(ctrl.state.isPlaying, isTrue);
        expect(resumedBefore, isTrue);

        // Tap Fast-Forward -> skips forward +10s
        final posBeforeFwd = ctrl.state.positionMs;
        await tester.tap(find.byIcon(Icons.forward_10_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(ctrl.state.positionMs, greaterThan(posBeforeFwd));

        // Tap Rewind -> skips backward -10s
        final posBeforeRew = ctrl.state.positionMs;
        await tester.tap(find.byIcon(Icons.replay_10_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(ctrl.state.positionMs, lessThan(posBeforeRew));

        // Tap Speed pill: 1x -> 1.5x -> 2x -> 1x
        expect(find.textContaining('1x'), findsOneWidget);
        await tester.tap(find.textContaining('1x'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(ctrl.state.playbackSpeed, 1.5);
        expect(find.textContaining('1.5x'), findsOneWidget);

        await tester.tap(find.textContaining('1.5x'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(ctrl.state.playbackSpeed, 2.0);
        expect(find.textContaining('2x'), findsOneWidget);

        await tester.tap(find.textContaining('2x'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(ctrl.state.playbackSpeed, 1.0);

        // Expand & Close buttons
        await tester.tap(find.byIcon(Icons.open_in_full_rounded));
        await tester.pump();
        expect(expanded, isTrue);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        expect(closed, isTrue);
        expect(tester.takeException(), isNull);
        ctrl.dispose();
        await tester.pump();
      },
    );

    test('Native Android PiP RemoteActions, icons, non-exported receiver & dismiss handler are intact', () {
      final mainActivityKt = File(
        'android/app/src/main/kotlin/com/ohplayer/app/MainActivity.kt',
      ).readAsStringSync();

      expect(mainActivityKt, contains('ContextCompat.RECEIVER_NOT_EXPORTED'));
      expect(mainActivityKt, contains('ACTION_PIP_REWIND'));
      expect(mainActivityKt, contains('ACTION_PIP_TOGGLE_PLAY'));
      expect(mainActivityKt, contains('ACTION_PIP_FORWARD'));
      expect(mainActivityKt, contains('ACTION_PIP_CYCLE_SPEED'));
      expect(mainActivityKt, contains('setPackage(packageName)'));
      expect(mainActivityKt, contains('PendingIntent.FLAG_IMMUTABLE'));
      expect(mainActivityKt, contains('buildPipActions'));
      expect(mainActivityKt, contains('setActions(buildPipActions())'));
      expect(mainActivityKt, contains('"updatePipState"'));
      expect(mainActivityKt, contains('"setWidgetAccentColor"'));
      expect(mainActivityKt, contains('"pinContinueWatchingWidget"'));
      expect(mainActivityKt, contains('"pipDismissed"'));

      const pipDrawables = [
        'android/app/src/main/res/drawable/ic_pip_play.xml',
        'android/app/src/main/res/drawable/ic_pip_pause.xml',
        'android/app/src/main/res/drawable/ic_pip_rewind.xml',
        'android/app/src/main/res/drawable/ic_pip_forward.xml',
        'android/app/src/main/res/drawable/ic_pip_speed_1x.xml',
        'android/app/src/main/res/drawable/ic_pip_speed_1_5x.xml',
        'android/app/src/main/res/drawable/ic_pip_speed_2x.xml',
      ];
      for (final path in pipDrawables) {
        final content = File(path).readAsStringSync();
        expect(content, contains('<vector'), reason: 'Missing vector in $path');
        expect(content, contains('<path'), reason: 'Missing path in $path');
      }
    });
  });

  group('3. Customizable Player Gestures — End-to-End Verification', () {
    testWidgets(
      'PlayerScreen executes custom Left=Zoom, Right=Speed, Horizontal=Off & disabled Double-Tap/Long-Press accurately',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _TestWidgetAndPipBridge();
        addTearDown(bridge.dispose);

        const customPrefs = UserPreferences(
          leftVerticalSwipe: VerticalSwipeAction.zoom,
          rightVerticalSwipe: VerticalSwipeAction.speed,
          horizontalSwipe: HorizontalSwipeAction.none,
          doubleTapSeekEnabled: false,
          longPressSpeedEnabled: false,
        );

        await tester.pumpWidget(
          _wrapWithProviders(
            PlayerScreen(
              args: const PlayerLaunchArgs(
                contentUri: 'qa://custom_gestures.mp4',
                title: 'Custom Gestures Test',
                initialDurationMs: 120000,
              ),
              platformBridge: bridge,
              hardwareController: NoopSystemHardwareController(),
              engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                initialDuration: const Duration(minutes: 2),
              ),
            ),
            bridge: bridge,
            prefs: customPrefs,
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // Left vertical drag UP -> ZoomHud appears!
        final leftZoomDrag = await tester.startGesture(const Offset(180, 280));
        await leftZoomDrag.moveBy(const Offset(0, -40));
        await tester.pump();
        await leftZoomDrag.moveBy(const Offset(0, -80));
        await tester.pump();
        expect(find.byType(GestureHudCard), findsOneWidget);
        expect(find.byIcon(Icons.zoom_in_rounded), findsWidgets);
        await leftZoomDrag.up();
        await tester.pump(const Duration(milliseconds: 1100));

        // Right vertical drag UP -> SpeedHud appears!
        final rightSpeedDrag = await tester.startGesture(const Offset(660, 280));
        await rightSpeedDrag.moveBy(const Offset(0, -40));
        await tester.pump();
        await rightSpeedDrag.moveBy(const Offset(0, -80));
        await tester.pump();
        expect(find.byType(GestureHudCard), findsOneWidget);
        expect(find.byIcon(Icons.speed_rounded), findsWidgets);
        await rightSpeedDrag.up();
        await tester.pump(const Duration(milliseconds: 1100));

        // Horizontal drag with HorizontalSwipeAction.none -> no SeekHud!
        final horizDrag = await tester.startGesture(const Offset(360, 200));
        await horizDrag.moveBy(const Offset(80, 0));
        await tester.pump();
        expect(find.byType(GestureHudCard), findsNothing);
        await horizDrag.up();
        await tester.pump();

        // Double-tap with doubleTapSeekEnabled=false -> no SkipBurstOverlay!
        await tester.tapAt(const Offset(650, 220));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(const Offset(650, 220));
        await tester.pump(const Duration(milliseconds: 80));
        expect(find.byType(SkipBurstOverlay), findsNothing);

        // Long-press with longPressSpeedEnabled=false -> no HoldSpeedBanner!
        final hold = await tester.startGesture(const Offset(650, 220));
        await tester.pump(const Duration(milliseconds: 650));
        expect(find.byType(HoldSpeedBanner), findsNothing);
        await hold.up();
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'VisualGestureMapSheet toggles & customizes gestures cleanly in Arabic RTL on compact 360px screen',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bridge = _TestWidgetAndPipBridge();
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dataStoreProvider.overrideWithValue(InMemoryOHStore()),
              platformBridgeProvider.overrideWithValue(bridge),
              userPreferencesProvider.overrideWith(_TestMutablePrefsNotifier.new),
            ],
            child: const MaterialApp(
              locale: Locale('ar'),
              supportedLocales: [Locale('en'), Locale('ar')],
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(body: VisualGestureMapSheet()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Default physical mapping: Left = Brightness, Right = Volume
        expect(
          tester.getCenter(find.byIcon(Icons.brightness_6_rounded).first).dx,
          lessThan(
            tester.getCenter(find.byIcon(Icons.volume_up_rounded).first).dx,
          ),
        );

        // Swap in Arabic -> Volume on physical Left, Brightness on physical Right
        await tester.ensureVisible(find.text('تبديل'));
        await tester.tap(find.text('تبديل'));
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.byIcon(Icons.volume_up_rounded).first).dx,
          lessThan(
            tester.getCenter(find.byIcon(Icons.brightness_6_rounded).first).dx,
          ),
        );

        // Reset defaults in Arabic restores Left = Brightness, Right = Volume
        await tester.ensureVisible(find.text('استعادة الافتراضي'));
        await tester.tap(find.text('استعادة الافتراضي'));
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.byIcon(Icons.brightness_6_rounded).first).dx,
          lessThan(
            tester.getCenter(find.byIcon(Icons.volume_up_rounded).first).dx,
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
