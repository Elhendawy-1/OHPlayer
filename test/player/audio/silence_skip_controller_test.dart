import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/data/db/in_memory_oh_store.dart';
import 'package:oh_player/data/prefs/user_preferences.dart';
import 'package:oh_player/player/audio/silence_skip_controller.dart';
import 'package:oh_player/player/engine/player_engine_adapter.dart';
import 'package:oh_player/ui/player/player_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

    test('computes adaptive skip rate clamped safely', () {
      expect(SilenceSkipController.computeSkipRate(1.0, 2500), 3.5);
      expect(SilenceSkipController.computeSkipRate(1.0, 900), 3.0);
      expect(SilenceSkipController.computeSkipRate(2.0, 2500), 4.0);
    });

    test('detects studio and noisy-room pauses with 120ms speech padding', () {
      final windows = <({int timeMs, double db})>[];
      // 0..1000ms speech (-14 dB)
      for (var t = 0; t < 1000; t += 40) {
        windows.add((timeMs: t, db: -14.0));
      }
      // 1000..2200ms silence (-42 dB noisy room)
      for (var t = 1000; t < 2200; t += 40) {
        windows.add((timeMs: t, db: -42.0));
      }
      // 2200..3000ms speech (-15 dB)
      for (var t = 2200; t < 3000; t += 40) {
        windows.add((timeMs: t, db: -15.0));
      }

      final detected = SilenceSkipController.detectFromRmsWindows(windows);
      expect(detected.length, 1);
      expect(detected.first.startMs, 1120);
      expect(detected.first.endMs, 2080);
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
