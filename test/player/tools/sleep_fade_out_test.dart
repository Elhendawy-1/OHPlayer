import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/player/tools/sleep_timer_controller.dart';

void main() {
  group('SleepTimerController fade-out', () {
    test('returns 1.0 outside final 10 seconds or when disabled', () {
      const far = SleepTimerCountdown(remainingMs: 30000, totalMinutes: 15);
      expect(
        SleepTimerController.computeFadeMultiplier(far, fadeOutEnabled: true),
        1.0,
      );

      const near = SleepTimerCountdown(remainingMs: 5000, totalMinutes: 15);
      expect(
        SleepTimerController.computeFadeMultiplier(near, fadeOutEnabled: false),
        1.0,
      );
      expect(
        SleepTimerController.computeFadeMultiplier(near, fadeOutEnabled: true),
        0.5,
      );
      expect(
        SleepTimerController.computeFadeMultiplier(
          const SleepTimerEndOfVideo(),
          fadeOutEnabled: true,
        ),
        1.0,
      );
      expect(
        SleepTimerController.computeFadeMultiplier(
          const SleepTimerOff(),
          fadeOutEnabled: true,
        ),
        1.0,
      );
    });
  });
}
