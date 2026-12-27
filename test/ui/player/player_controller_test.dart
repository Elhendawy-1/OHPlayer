import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/config/app_config.dart';
import 'package:oh_player/core/config/player_action_config.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/db/oh_database.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/player/gestures/system_hardware_controller.dart';
import 'package:oh_player/player/skip/custom_skip_controller.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('A spoken video result wins over history without a resume prompt',
      () async {
    final store = InMemoryOHStore();
    await store.upsertHistory(
      VideoHistoriesCompanion.insert(
        contentUri: 'qa://movie.mkv',
        title: 'Test Movie',
        lastPositionMs: 12000,
        durationMs: 120000,
        savedSpeed: const Value(1.5),
        lastPlayedAt: 1000,
      ),
    );

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = await container.read(userPreferencesProvider.future);
    final prefsNotifier = container.read(userPreferencesProvider.notifier);

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://movie.mkv',
        title: 'Test Movie',
        initialDurationMs: 120000,
        searchPositionMs: 8100,
      ),
      dataStore: store,
      preferencesNotifier: prefsNotifier,
      initialPreferences: prefs,
      engineFactory: (_) => QaPreviewPlayerEngineAdapter(
        initialDuration: const Duration(milliseconds: 120000),
      ),
    );
    addTearDown(ctrl.dispose);

    await ctrl.init();
    expect(ctrl.state.resumePromptPositionMs, isNull);
    expect(ctrl.state.positionMs, 8100);
  });

  test('PlayerController resumes saved history, skips, speeds, and cycles decoder/resize',
      () async {
    final store = InMemoryOHStore();
    await store.upsertHistory(
      VideoHistoriesCompanion.insert(
        contentUri: 'qa://movie.mkv',
        title: 'Test Movie',
        lastPositionMs: 12000,
        durationMs: 120000,
        savedSpeed: const Value(1.5),
        lastPlayedAt: 1000,
      ),
    );

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = await container.read(userPreferencesProvider.future);
    final prefsNotifier = container.read(userPreferencesProvider.notifier);

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://movie.mkv',
        title: 'Test Movie',
        initialDurationMs: 120000,
      ),
      dataStore: store,
      preferencesNotifier: prefsNotifier,
      initialPreferences: prefs,
      engineFactory: (_) => QaPreviewPlayerEngineAdapter(
        initialDuration: const Duration(milliseconds: 120000),
      ),
    );
    addTearDown(ctrl.dispose);

    await ctrl.init();
    expect(ctrl.state.resumePromptPositionMs, 12000);
    expect(ctrl.state.playbackSpeed, 1.5);

    await ctrl.triggerSkip(SkipDirection.forward);
    expect(ctrl.state.activeSkipBurst?.totalDeltaSeconds, 10);

    await ctrl.setPlaybackSpeed(2.0);
    expect(ctrl.state.playbackSpeed, 2.0);

    ctrl.cycleResizeMode();
    expect(ctrl.state.resizeMode, VideoResizeMode.crop);

    await ctrl.cycleDecoderMode();
    expect(ctrl.state.decoderMode, DecoderMode.software);

    // 95% completion marks watched
    await ctrl.seekTo(116000);
    await ctrl.persistHistory();
    final saved = await store.getHistory('qa://movie.mkv');
    expect(saved?.isCompleted, isTrue);
  });

  test('Vault playback never writes to watch history', () async {
    final store = InMemoryOHStore();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = await container.read(userPreferencesProvider.future);
    final prefsNotifier = container.read(userPreferencesProvider.notifier);

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://secret.mkv',
        title: 'Secret',
        initialDurationMs: 60000,
        isVaultPlayback: true,
      ),
      dataStore: store,
      preferencesNotifier: prefsNotifier,
      initialPreferences: prefs,
      engineFactory: (_) => QaPreviewPlayerEngineAdapter(
        initialDuration: const Duration(milliseconds: 60000),
      ),
    );
    await ctrl.init();
    await ctrl.seekTo(25000);
    await ctrl.persistHistory();
    expect(await store.getHistory('qa://secret.mkv'), isNull);
    ctrl.dispose();
  });

  test('Phase 4 gestures, hold-to-2x, zoom/pan, lock modes & PiP pause guard',
      () async {
    final store = InMemoryOHStore();
    final hw = NoopSystemHardwareController();
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefs = await container.read(userPreferencesProvider.future);
    final prefsNotifier = container.read(userPreferencesProvider.notifier);

    final ctrl = PlayerController(
      args: const PlayerLaunchArgs(
        contentUri: 'qa://p4.mkv',
        title: 'Phase 4 Test',
        initialDurationMs: 60000,
      ),
      dataStore: store,
      preferencesNotifier: prefsNotifier,
      initialPreferences: prefs,
      hardwareController: hw,
      engineFactory: (_) => QaPreviewPlayerEngineAdapter(
        initialDuration: const Duration(milliseconds: 60000),
      ),
    );
    await ctrl.init();

    // Hold-to-2x
    ctrl.setHoldFastForward(true);
    expect(ctrl.state.isHoldFastForward, isTrue);
    ctrl.setHoldFastForward(false);
    expect(ctrl.state.isHoldFastForward, isFalse);

    // Brightness gesture (extra-dim)
    ctrl.updateBrightnessGesture(-0.3);
    expect(ctrl.state.brightnessLevel, closeTo(-0.3, 0.001));
    expect(ctrl.state.activeGestureHud, isA<BrightnessHud>());

    // Volume boost & mute/unmute
    ctrl.updateVolumeGesture(145);
    expect(ctrl.state.volumePercent, 145);
    expect(ctrl.state.isMuted, isFalse);
    ctrl.toggleMute();
    expect(ctrl.state.isMuted, isTrue);
    ctrl.toggleMute();
    expect(ctrl.state.isMuted, isFalse);
    expect(ctrl.state.volumePercent, 145);

    // Zoom & pan clamping + reset
    ctrl.updateZoomAndPan(2.0, 50.0, -30.0);
    expect(ctrl.state.zoomScale, 2.0);
    expect(ctrl.state.panX, 50.0);
    ctrl.resetZoomAndPan();
    expect(ctrl.state.zoomScale, 1.0);
    expect(ctrl.state.panX, 0.0);

    // Lock mode cycle & guards
    ctrl.cycleLockMode();
    expect(ctrl.state.lockMode, LockMode.touchLock);
    expect(ctrl.state.controlsVisible, isFalse);
    final posBefore = ctrl.state.positionMs;
    await ctrl.triggerSkip(SkipDirection.forward);
    expect(ctrl.state.positionMs, posBefore);
    ctrl.cycleLockMode();
    expect(ctrl.state.lockMode, LockMode.kidsLock);
    ctrl.unlock();
    expect(ctrl.state.lockMode, LockMode.unlocked);
    expect(ctrl.state.controlsVisible, isTrue);

    // PiP / BG audio prevents pause on app background
    ctrl.setPipMode(true);
    ctrl.onAppPaused();
    expect(ctrl.state.isPlaying, isTrue);
    ctrl.setPipMode(false);
    ctrl.onAppPaused();
    await Future<void>.delayed(Duration.zero);
    expect(ctrl.state.isPlaying, isFalse);

    // syncPreferences updates actionBarButtons & holdSpeed
    ctrl.syncPreferences(
      prefs.copyWith(
        holdSpeed: 2.5,
        actionBarButtons: const [
          PlayerActionButton.lock,
          PlayerActionButton.mute,
        ],
      ),
    );
    expect(ctrl.state.holdSpeed, 2.5);
    expect(ctrl.state.actionBarButtons.length, 2);

    ctrl.dispose();
    expect(hw.resetCalled, isTrue);
    expect(hw.showSystemVolumeUi, isTrue);
  });
}
