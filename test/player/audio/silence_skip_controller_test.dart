import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/player/audio/silence_skip_controller.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<({int timeMs, double db})> _makeSegment(
  int startMs,
  int endMs,
  double db, {
  int stepMs = 40,
}) {
  final out = <({int timeMs, double db})>[];
  for (var t = startMs; t < endMs; t += stepMs) {
    out.add((timeMs: t, db: db));
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SkipSilenceConfig', () {
    test('normalizes out-of-range parameters and computes stable hash', () {
      const raw = SkipSilenceConfig(
        sensitivity: SkipSilenceSensitivity.high,
        minSilenceMs: 100,
        retainedPauseMs: 900,
        speechPaddingMs: 10,
        musicAware: false,
      );
      final n = raw.normalized();
      expect(n.minSilenceMs, 300);
      expect(n.retainedPauseMs, 600);
      expect(n.speechPaddingMs, 80);
      expect(n.musicAware, isFalse);
      expect(raw.configHash, 'high|300|600|80|false');
    });
  });

  group('SilenceSkipController', () {
    test('merges overlapping/adjacent intervals and searches in O(log N)', () {
      final ctrl = SilenceSkipController();
      ctrl.addIntervals(const [
        SilenceInterval(startMs: 5000, endMs: 7000),
        SilenceInterval(startMs: 1000, endMs: 2500),
        SilenceInterval(startMs: 2550, endMs: 3200), // within 80ms gap -> merge
        SilenceInterval(startMs: 6500, endMs: 8000), // overlaps -> merge
      ]);

      expect(ctrl.intervalCount, 2);
      expect(ctrl.findContaining(999), isNull);
      expect(
        ctrl.findContaining(1500),
        const SilenceInterval(startMs: 1000, endMs: 3200),
      );
      expect(ctrl.findContaining(3200), isNull);
      expect(
        ctrl.findContaining(7500),
        const SilenceInterval(startMs: 5000, endMs: 8000),
      );
    });

    test('tracks lastConfigHash and cooldown state', () {
      final ctrl = SilenceSkipController();
      const cfg = SkipSilenceConfig(sensitivity: SkipSilenceSensitivity.low);
      ctrl.updateConfig(cfg);
      expect(ctrl.lastConfigHash, cfg.configHash);

      ctrl.notifySeek(nowMs: 1000);
      expect(ctrl.isInCooldownAt(1200), isTrue);
      expect(ctrl.isInCooldownAt(1400), isFalse);

      ctrl.notifyExitSilence(nowMs: 2000);
      expect(ctrl.isInCooldownAt(2100), isTrue);
      expect(ctrl.isInCooldownAt(2200), isFalse);
    });

    test('computes adaptive skip rate clamped safely', () {
      expect(SilenceSkipController.computeSkipRate(1.0, 2500), 3.5);
      expect(SilenceSkipController.computeSkipRate(1.0, 900), 3.0);
      expect(SilenceSkipController.computeSkipRate(2.0, 2500), 4.0);
    });

    test('computeTargetRate smoothly decelerates 180ms before interval end', () {
      final ctrl = SilenceSkipController();
      ctrl.addIntervals(const [
        SilenceInterval(startMs: 1000, endMs: 5000),
      ]);

      final midRate = ctrl.computeTargetRate(
        positionMs: 2000,
        baseSpeed: 1.0,
        nowMs: 10000,
      );
      expect(midRate, 3.5);

      // 90ms remaining -> halfway between baseSpeed (1.0) and skipRate (3.0)
      final decelRate = ctrl.computeTargetRate(
        positionMs: 4910,
        baseSpeed: 1.0,
        nowMs: 10100,
      );
      expect(decelRate, closeTo(2.0, 0.05));

      // Outside interval -> returns baseSpeed and triggers exit cooldown
      final afterRate = ctrl.computeTargetRate(
        positionMs: 5050,
        baseSpeed: 1.0,
        nowMs: 10200,
      );
      expect(afterRate, 1.0);
      expect(ctrl.isInCooldownAt(10300), isTrue);
    });

    test('computeTargetRate respects multiple playback speeds (0.25x..3.0x)', () {
      final ctrl = SilenceSkipController();
      ctrl.addIntervals(const [
        SilenceInterval(startMs: 1000, endMs: 6000),
      ]);

      expect(
        ctrl.computeTargetRate(positionMs: 1500, baseSpeed: 0.25, nowMs: 1000),
        3.0,
      );
      expect(
        ctrl.computeTargetRate(positionMs: 2000, baseSpeed: 1.5, nowMs: 1100),
        4.0,
      );
      expect(
        ctrl.computeTargetRate(positionMs: 2500, baseSpeed: 3.0, nowMs: 1200),
        4.0,
      );
      // Outside silence, base speed is preserved up to 3.0x
      ctrl.clear();
      expect(
        ctrl.computeTargetRate(positionMs: 2500, baseSpeed: 2.5, nowMs: 2000),
        2.5,
      );
      expect(
        ctrl.computeTargetRate(positionMs: 2500, baseSpeed: 0.1, nowMs: 2100),
        0.25,
      );
    });

    test('monotonic position guard suppresses skip on backward seek', () {
      final ctrl = SilenceSkipController();
      ctrl.addIntervals(const [
        SilenceInterval(startMs: 1000, endMs: 5000),
      ]);

      final active = ctrl.computeTargetRate(
        positionMs: 3000,
        baseSpeed: 1.0,
        nowMs: 5000,
      );
      expect(active, 3.5);

      // Backward jump > 150ms triggers seek cooldown
      final afterSeek = ctrl.computeTargetRate(
        positionMs: 2000,
        baseSpeed: 1.0,
        nowMs: 5100,
      );
      expect(afterSeek, 1.0);
      expect(ctrl.isInCooldownAt(5300), isTrue);
      expect(ctrl.isInCooldownAt(5500), isFalse);
    });

    test('legacy detectFromRmsWindows detects studio and noisy-room pauses', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 1000, -14.0),
        ..._makeSegment(1000, 2200, -42.0),
        ..._makeSegment(2200, 3000, -15.0),
      ];

      final detected = SilenceSkipController.detectFromRmsWindows(windows);
      expect(detected.length, 1);
      expect(detected.first.startMs, 1120);
      expect(detected.first.endMs, 2080);
    });

    test('adaptive VAD detects long pauses in clear speech with padding', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 1200, -16.0),
        ..._makeSegment(1200, 3200, -52.0),
        ..._makeSegment(3200, 4400, -15.0),
      ];
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(
          minSilenceMs: 650,
          retainedPauseMs: 200,
          speechPaddingMs: 150,
        ),
      );
      expect(detected.length, 1);
      expect(detected.first.startMs, greaterThanOrEqualTo(1200));
      expect(detected.first.endMs, lessThanOrEqualTo(3200));
    });

    test('adaptive VAD preserves short natural pauses', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 1200, -16.0),
        ..._makeSegment(1200, 1600, -52.0), // 400ms natural pause
        ..._makeSegment(1600, 3000, -16.0),
      ];
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(minSilenceMs: 650),
      );
      expect(detected, isEmpty);
    });

    test('adaptive VAD protects quiet/whispered speech and fricatives', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 600, -52.0), // room floor baseline
        ..._makeSegment(600, 1400, -16.0), // normal speech
        ..._makeSegment(1400, 2600, -40.0), // quiet whisper above -52 dB floor
        ..._makeSegment(2600, 3400, -16.0),
      ];
      final zcrs = List<double>.filled(windows.length, 0.20);
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(
          sensitivity: SkipSilenceSensitivity.low,
          minSilenceMs: 650,
        ),
        zcrs: zcrs,
      );
      expect(detected, isEmpty);
    });

    test('adaptive VAD handles noisy recordings', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 1500, -14.0),
        ..._makeSegment(1500, 3500, -34.0), // room noise floor
        ..._makeSegment(3500, 5000, -14.0),
      ];
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(minSilenceMs: 650),
      );
      expect(detected.length, 1);
    });

    test('adaptive VAD suppresses skipping on music-only when musicAware=true', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 4000, -18.0),
        ..._makeSegment(4000, 5500, -45.0),
        ..._makeSegment(5500, 7000, -18.0),
      ];
      final voiceRatios = List<double>.filled(windows.length, 0.30);
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(musicAware: true, minSilenceMs: 650),
        voiceRatios: voiceRatios,
      );
      expect(detected.every((i) => i.durationMs < 500), isTrue);
    });

    test('adaptive VAD handles speech+music without excessive skipping', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 1600, -16.0),
        ..._makeSegment(1600, 3400, -24.0), // music bed during pause
        ..._makeSegment(3400, 5000, -16.0),
      ];
      final voiceRatios = List<double>.generate(
        windows.length,
        (i) => (windows[i].timeMs >= 1600 && windows[i].timeMs < 3400)
            ? 0.35
            : 0.78,
      );
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(musicAware: true, minSilenceMs: 650),
        voiceRatios: voiceRatios,
      );
      expect(detected.every((i) => i.durationMs < 500), isTrue);
    });

    test('adaptive VAD handles multiple speakers with different loudness', () {
      final windows = <({int timeMs, double db})>[
        ..._makeSegment(0, 1200, -12.0), // loud speaker
        ..._makeSegment(1200, 2800, -54.0), // silence
        ..._makeSegment(2800, 4000, -24.0), // softer speaker
      ];
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(minSilenceMs: 650),
      );
      expect(detected.length, 1);
    });

    test('adaptive VAD handles pure silence safely', () {
      final windows = _makeSegment(0, 3000, -60.0);
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(minSilenceMs: 650),
      );
      expect(detected.length, 1);
      expect(detected.first.startMs, 150);
      expect(detected.first.endMs, 2850);
    });

    test('hysteresis prevents flapping near threshold', () {
      final windows = <({int timeMs, double db})>[];
      // Establish speech and floor
      windows.addAll(_makeSegment(0, 800, -16.0));
      windows.addAll(_makeSegment(800, 1600, -50.0));
      // Oscillate around exit threshold inside hangover
      for (var t = 1600; t < 2400; t += 40) {
        windows.add((timeMs: t, db: (t ~/ 40).isEven ? -43.0 : -49.0));
      }
      windows.addAll(_makeSegment(2400, 3200, -16.0));
      final detected = SilenceSkipController.detectFromRmsWindows(
        windows,
        config: const SkipSilenceConfig(minSilenceMs: 650),
      );
      expect(detected.length, lessThanOrEqualTo(1));
    });

    test('PlayerController activates and exits silence skip without mutating base speed', () async {
      SharedPreferences.setMockInitialValues({});
      final prefsRepo = UserPreferencesRepository();
      final store = InMemoryOHStore();
      addTearDown(store.close);
      final container = ProviderContainer(
        overrides: [
          preferencesRepositoryProvider.overrideWithValue(prefsRepo),
        ],
      );
      addTearDown(container.dispose);
      final prefsNotifier = container.read(userPreferencesProvider.notifier);
      final initialPrefs = await container.read(userPreferencesProvider.future);

      final engine = QaPreviewPlayerEngineAdapter(
        initialDuration: const Duration(seconds: 20),
      );
      final controller = PlayerController(
        args: const PlayerLaunchArgs(
          contentUri: 'qa://lecture.mp4',
          title: 'Lecture',
          initialDurationMs: 20000,
        ),
        dataStore: store,
        preferencesNotifier: prefsNotifier,
        initialPreferences: initialPrefs,
        engineFactory: (_) => engine,
      );
      addTearDown(controller.dispose);

      await controller.init();
      await controller.toggleSkipSilence(true);
      controller.ingestSilenceIntervalsForTest(const [
        SilenceInterval(startMs: 2000, endMs: 6000),
      ]);

      await controller.seekTo(2500);
      controller.ingestSilenceIntervalsForTest(const [
        SilenceInterval(startMs: 2000, endMs: 6000),
      ]);
      expect(controller.state.isSkippingSilenceActive, isTrue);
      expect(controller.state.playbackSpeed, 1.0);

      await controller.toggleSkipSilence(false);
      expect(controller.state.isSkippingSilenceActive, isFalse);
      expect(controller.state.playbackSpeed, 1.0);
    });
  });
}
