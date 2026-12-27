import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/platform/oh_platform_bridge.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/media/video_models.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/data/stats/watch_stats_analyzer.dart';
import 'package:oh_player/data/store/extended_metadata_store.dart';
import 'package:oh_player/l10n/app_localizations.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/gesture_math.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/player/skip/custom_skip_controller.dart';
import 'package:oh_player/ui/components/oh_dialogs.dart';
import 'package:oh_player/ui/components/visual_gesture_map_sheet.dart';
import 'package:oh_player/ui/player/custom_skip_controls.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:oh_player/ui/player/player_overlays.dart';
import 'package:oh_player/ui/player/player_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlayerBridge extends OHPlatformBridge {
  @override
  Stream<Map<String, dynamic>> get events => const Stream.empty();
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
  Future<String> getAudioOutputName() async => 'Speaker';
  @override
  Future<bool> isAndroidEmulator() async => false;
  @override
  Future<DeviceCapabilities> getDeviceCapabilities() async =>
      DeviceCapabilities.fallback();
  @override
  Future<void> updateNowPlaying({
    required String title,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
  }) async {}
}

class _InMemoryPrefsNotifier extends UserPreferencesNotifier {
  @override
  Future<UserPreferences> build() async => const UserPreferences();

  @override
  Future<void> setLeftVerticalSwipe(VerticalSwipeAction action) async {
    final c = state.value ?? const UserPreferences();
    state = AsyncData(c.copyWith(leftVerticalSwipe: action));
  }

  @override
  Future<void> setRightVerticalSwipe(VerticalSwipeAction action) async {
    final c = state.value ?? const UserPreferences();
    state = AsyncData(c.copyWith(rightVerticalSwipe: action));
  }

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
  Future<void> setHorizontalSwipe(HorizontalSwipeAction action) async {
    final c = state.value ?? const UserPreferences();
    state = AsyncData(c.copyWith(horizontalSwipe: action));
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

Widget _wrapApp(Widget child, {Locale locale = const Locale('en')}) {
  return ProviderScope(
    overrides: [
      dataStoreProvider.overrideWithValue(InMemoryOHStore()),
      userPreferencesProvider.overrideWith(_InMemoryPrefsNotifier.new),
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
      home: child,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Actual Watch Time Tracking', () {
    test('WatchStatsAnalyzer uses ONLY actualWatchedSec, never skipped positions', () {
      const skippedMovie = VideoItem(
        id: 1,
        contentUri: 'file:///skipped.mp4',
        displayName: 'skipped.mp4',
        title: 'Skipped 2h Movie',
        folderId: 'movies',
        folderName: 'Movies',
        durationMs: 7200000,
        sizeBytes: 500000000,
        width: 1920,
        height: 1080,
        mimeType: 'video/mp4',
        dateAddedSec: 1000,
        lastPositionMs: 7200000,
        isCompleted: true,
        savedSpeed: 2.0,
      );

      final stats = WatchStatsAnalyzer.analyze(
        [skippedMovie],
        actualWatchedSec: 15,
        folderActualWatchedSec: const {'movies': 15},
        extraTimeSavedSec: 5,
      );

      expect(stats.totalWatchedMs, 15000);
      expect(stats.timeSavedSec, 5);
      expect(stats.topFolders.first.watchedMs, 15000);
    });

    test('ExtendedMetadataNotifier records actual watch time and skips incognito', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final n = container.read(extendedMetadataProvider.notifier);
      n.recordActualWatchTime(seconds: 12, folderId: 'courses');
      n.addTimeSavedSeconds(4);

      expect(container.read(extendedMetadataProvider).actualWatchedSec, 12);
      expect(
        container.read(extendedMetadataProvider).folderActualWatchedSec['courses'],
        12,
      );
      expect(container.read(extendedMetadataProvider).totalTimeSavedSec, 4);

      // Incognito mode ignores recording
      n.setIncognitoMode(true);
      n.recordActualWatchTime(seconds: 30, folderId: 'courses');
      n.addTimeSavedSeconds(10);
      expect(container.read(extendedMetadataProvider).actualWatchedSec, 12);
      expect(container.read(extendedMetadataProvider).totalTimeSavedSec, 4);
    });

    test('PlayerController tracks real playing seconds only (ignores skips and pauses)', () async {
      final store = InMemoryOHStore();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final prefs = await container.read(userPreferencesProvider.future);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);

      var recordedSec = 0;
      String? recordedFolder;
      final ctrl = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://watch.mp4',
          title: 'Watch Timer Test',
          folderId: 'study_folder',
          initialDurationMs: 600000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: prefs,
        engineFactory: (_) => QaPreviewPlayerEngineAdapter(
          initialDuration: const Duration(minutes: 10),
        ),
        onRecordActualWatchSeconds: (sec, folderId) {
          recordedSec += sec;
          recordedFolder = folderId;
        },
      );

      await ctrl.init();
      // Skipping forward adds 0 real watch seconds
      await ctrl.triggerSkip(SkipDirection.forward);
      await ctrl.seekTo(300000);
      expect(ctrl.sessionActualWatchSec, 0);

      // Play for ~2.2 real seconds
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      final watched = ctrl.sessionActualWatchSec;
      expect(watched, greaterThanOrEqualTo(2));

      // Pause flushes immediately
      await ctrl.togglePlayPause();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(recordedSec, watched);
      expect(recordedFolder, 'study_folder');

      // Pausing for ~1.1s adds 0 more seconds
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(ctrl.sessionActualWatchSec, watched);

      ctrl.dispose();
    });
  });

  group('Top Floating OLED Toast', () {
    testWidgets('showOhSnackBar renders floating toast at top and triggers action', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var tappedAction = false;
      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showOhSnackBar(
                    context,
                    'Library updated',
                    actionLabel: 'View',
                    onAction: () => tappedAction = true,
                    icon: Icons.sync_rounded,
                  ),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final toastPos = tester.getTopLeft(find.text('Library updated'));
      expect(toastPos.dy, lessThan(160));
      expect(find.byIcon(Icons.sync_rounded), findsOneWidget);

      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(tappedAction, isTrue);
      expect(find.text('Library updated'), findsNothing);
    });
  });

  group('Player Gesture Mapping, Pause Auto-Hide & No Next-Video Pill', () {
    test('GestureMath maps right=volume/forward and left=brightness/backward by default', () {
      expect(
        GestureMath.resolveVerticalDragZone(x: 300, viewportWidth: 400),
        VerticalDragZone.volume,
      );
      expect(
        GestureMath.resolveVerticalDragZone(x: 100, viewportWidth: 400),
        VerticalDragZone.brightness,
      );
      expect(
        GestureMath.resolveDoubleTapSkipDirection(x: 300, viewportWidth: 400),
        SkipDirection.forward,
      );
      expect(
        GestureMath.resolveDoubleTapSkipDirection(x: 100, viewportWidth: 400),
        SkipDirection.backward,
      );
    });

    test('GestureMath supports custom swipe zoom, speed, seek, and dynamic sides', () {
      expect(
        GestureMath.resolveVerticalSwipeAction(
          x: 100,
          viewportWidth: 400,
          leftAction: VerticalSwipeAction.zoom,
          rightAction: VerticalSwipeAction.speed,
        ),
        VerticalSwipeAction.zoom,
      );
      expect(
        GestureMath.resolveVerticalSwipeAction(
          x: 300,
          viewportWidth: 400,
          leftAction: VerticalSwipeAction.zoom,
          rightAction: VerticalSwipeAction.speed,
        ),
        VerticalSwipeAction.speed,
      );
      final zoomed = GestureMath.computeSwipeZoom(
        currentScale: 1.0,
        delta: -120,
        viewportExtent: 400,
        invertSign: true,
      );
      expect(zoomed, greaterThan(1.0));
      expect(zoomed, lessThanOrEqualTo(GestureMath.maxZoom));

      final sped = GestureMath.computeGestureSpeed(
        currentSpeed: 1.0,
        delta: -100,
        viewportExtent: 400,
        invertSign: true,
      );
      expect(GestureMath.snapGestureSpeed(sped), greaterThan(1.0));
      expect(
        GestureMath.computeVerticalSeekDeltaMs(
          deltaY: -100,
          viewportHeight: 400,
          durationMs: 120000,
        ),
        greaterThan(0),
      );
    });

    test('UserPreferencesNotifier persists custom gestures, swap & reset', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final n = container.read(userPreferencesProvider.notifier);

      await container.read(userPreferencesProvider.future);
      expect(
        container.read(userPreferencesProvider).value!.leftVerticalSwipe,
        VerticalSwipeAction.brightness,
      );
      expect(
        container.read(userPreferencesProvider).value!.rightVerticalSwipe,
        VerticalSwipeAction.volume,
      );

      await n.swapVerticalSwipeSides();
      expect(
        container.read(userPreferencesProvider).value!.leftVerticalSwipe,
        VerticalSwipeAction.volume,
      );
      expect(
        container.read(userPreferencesProvider).value!.rightVerticalSwipe,
        VerticalSwipeAction.brightness,
      );

      await n.setLeftVerticalSwipe(VerticalSwipeAction.zoom);
      await n.setRightVerticalSwipe(VerticalSwipeAction.speed);
      await n.setHorizontalSwipe(HorizontalSwipeAction.zoom);
      await n.setDoubleTapSeekEnabled(false);
      await n.setPinchZoomEnabled(false);
      await n.setLongPressSpeedEnabled(false);

      final reloaded = await UserPreferencesRepository().load();
      expect(reloaded.leftVerticalSwipe, VerticalSwipeAction.zoom);
      expect(reloaded.rightVerticalSwipe, VerticalSwipeAction.speed);
      expect(reloaded.horizontalSwipe, HorizontalSwipeAction.zoom);
      expect(reloaded.doubleTapSeekEnabled, isFalse);
      expect(reloaded.pinchZoomEnabled, isFalse);
      expect(reloaded.longPressSpeedEnabled, isFalse);
      expect(reloaded.hasCustomGestures, isTrue);

      await n.resetGestureSettings();
      final reset = await UserPreferencesRepository().load();
      expect(reset.hasCustomGestures, isFalse);
      expect(reset.leftVerticalSwipe, VerticalSwipeAction.brightness);
      expect(reset.rightVerticalSwipe, VerticalSwipeAction.volume);
    });

    testWidgets('VisualGestureMapSheet keeps Brightness on physical LEFT and Volume on RIGHT by default in AR RTL', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          const Scaffold(body: VisualGestureMapSheet()),
          locale: const Locale('ar'),
        ),
      );
      await tester.pumpAndSettle();

      final brightX =
          tester.getCenter(find.byIcon(Icons.brightness_6_rounded).first).dx;
      final volX =
          tester.getCenter(find.byIcon(Icons.volume_up_rounded).first).dx;
      expect(brightX, lessThan(volX));
    });

    testWidgets('VisualGestureMapSheet supports 1-tap swap, Zoom assignment & Reset Defaults', (tester) async {
      await tester.pumpWidget(
        _wrapApp(const Scaffold(body: VisualGestureMapSheet())),
      );
      await tester.pumpAndSettle();

      // Default: Brightness LEFT, Volume RIGHT
      expect(
        tester.getCenter(find.byIcon(Icons.brightness_6_rounded).first).dx,
        lessThan(
          tester.getCenter(find.byIcon(Icons.volume_up_rounded).first).dx,
        ),
      );

      // Tap Swap -> Volume LEFT, Brightness RIGHT
      await tester.ensureVisible(find.text('Swap'));
      await tester.tap(find.text('Swap'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        tester.getCenter(find.byIcon(Icons.volume_up_rounded).first).dx,
        lessThan(
          tester.getCenter(find.byIcon(Icons.brightness_6_rounded).first).dx,
        ),
      );

      // Assign Zoom In / Out to selected Left side
      await tester.ensureVisible(find.text('Zoom In / Out').first);
      await tester.tap(find.text('Zoom In / Out').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byIcon(Icons.zoom_in_rounded), findsWidgets);

      // Reset Defaults restores Brightness LEFT, Volume RIGHT
      await tester.ensureVisible(find.text('Reset Defaults'));
      await tester.tap(find.text('Reset Defaults'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        tester.getCenter(find.byIcon(Icons.brightness_6_rounded).first).dx,
        lessThan(
          tester.getCenter(find.byIcon(Icons.volume_up_rounded).first).dx,
        ),
      );
    });

    testWidgets(
      'PlayerScreen: pause auto-hides controls after 2.5s, double-tap right/left skips ±10s, long-press 2x, no next-video pill',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const ep1 = VideoItem(
          id: 1,
          contentUri: 'qa://short/clip1.mp4',
          displayName: 'clip1.mp4',
          title: 'Short Clip 1',
          folderId: 'shorts',
          folderName: 'Shorts',
          durationMs: 60000,
          sizeBytes: 1024,
          width: 1280,
          height: 720,
          mimeType: 'video/mp4',
          dateAddedSec: 100,
        );
        const ep2 = VideoItem(
          id: 2,
          contentUri: 'qa://short/clip2.mp4',
          displayName: 'clip2.mp4',
          title: 'Short Clip 2',
          folderId: 'shorts',
          folderName: 'Shorts',
          durationMs: 10000,
          sizeBytes: 1024,
          width: 1280,
          height: 720,
          mimeType: 'video/mp4',
          dateAddedSec: 101,
        );

        final bridge = _FakePlayerBridge();
        await tester.pumpWidget(
          _wrapApp(
            PlayerScreen(
              args: const PlayerLaunchArgs(
                contentUri: 'qa://short/clip1.mp4',
                title: 'Short Clip 1',
                initialDurationMs: 60000,
                playlistVideos: [ep1, ep2],
              ),
              platformBridge: bridge,
              hardwareController: NoopSystemHardwareController(),
              engineFactory: (_) => QaPreviewPlayerEngineAdapter(
                initialDuration: const Duration(seconds: 60),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tapAt(tester.getCenter(find.byType(PlayerScreen)));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 250));
        // Next Episode pill must NEVER appear on a short/regular video
        expect(find.byIcon(Icons.skip_next_rounded), findsNothing);
        expect(find.text('Short Clip 2'), findsNothing);

        // Verify playback initialized cleanly
        expect(
          tester
              .widget<CenterPlayPauseButton>(find.byType(CenterPlayPauseButton))
              .isPlaying,
          isTrue,
        );

        // Long-press on open video area -> HoldSpeedBanner 2x
        final hold = await tester.startGesture(const Offset(650, 220));
        await tester.pump(const Duration(milliseconds: 650));
        expect(find.byType(HoldSpeedBanner), findsOneWidget);
        await hold.up();
        await tester.pump();
        expect(find.byType(HoldSpeedBanner), findsNothing);

        // Double-tap RIGHT side -> +10s forward burst
        await tester.tapAt(const Offset(650, 220));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(const Offset(650, 220));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(SkipBurstOverlay), findsOneWidget);
        expect(find.textContaining('+10s'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1000));

        // Double-tap LEFT side -> -10s rewind burst
        await tester.tapAt(const Offset(180, 220));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(const Offset(180, 220));
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(SkipBurstOverlay), findsOneWidget);
        expect(find.textContaining('-10s'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1000));

        // Vertical drag UP on RIGHT side -> VolumeHud (swapped default)
        final rightDrag = await tester.startGesture(const Offset(650, 260));
        await rightDrag.moveBy(const Offset(0, -40));
        await tester.pump();
        await rightDrag.moveBy(const Offset(0, -60));
        await tester.pump();
        expect(find.byIcon(Icons.volume_up_rounded), findsWidgets);
        await rightDrag.up();
        await tester.pump(const Duration(milliseconds: 400));

        // Vertical drag UP on LEFT side -> BrightnessHud (swapped default)
        final leftDrag = await tester.startGesture(const Offset(180, 260));
        await leftDrag.moveBy(const Offset(0, -40));
        await tester.pump();
        await leftDrag.moveBy(const Offset(0, -60));
        await tester.pump();
        expect(find.byIcon(Icons.brightness_6_rounded), findsWidgets);
        await leftDrag.up();
        await tester.pump(const Duration(milliseconds: 400));

        // Pause playback -> controls auto-hide after 2.5s
        final playPauseFinder = find.byType(CenterPlayPauseButton);
        expect(playPauseFinder, findsOneWidget);
        await tester.tap(playPauseFinder);
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          tester.widget<CenterPlayPauseButton>(playPauseFinder).isPlaying,
          isFalse,
        );

        await tester.pump(const Duration(milliseconds: 2600));
        final opacityWidget = tester.widget<AnimatedOpacity>(
          find.byType(AnimatedOpacity).first,
        );
        expect(opacityWidget.opacity, 0.0);

        expect(tester.takeException(), isNull);
      },
    );
  });
}
