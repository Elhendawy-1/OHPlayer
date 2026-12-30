import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/player/tools/sleep_timer_controller.dart';

void main() {
  group('SleepTimerController advanced modes', () {
    test('startTrackCount and decrementTrack count down and trigger pause', () {
      expect(SleepTimerController.startTrackCount(0), isA<SleepTimerOff>());
      expect(SleepTimerController.startTrackCount(-2), isA<SleepTimerOff>());

      final initial = SleepTimerController.startTrackCount(3);
      expect(initial, isA<SleepTimerTrackCount>());
      expect(SleepTimerController.formatRemaining(initial), '3T');

      final step1 = SleepTimerController.decrementTrack(initial);
      expect(step1.shouldPause, isFalse);
      expect(SleepTimerController.formatRemaining(step1.mode), '2T');

      final step2 = SleepTimerController.decrementTrack(step1.mode);
      expect(step2.shouldPause, isFalse);
      expect(SleepTimerController.formatRemaining(step2.mode), '1T');

      final step3 = SleepTimerController.decrementTrack(step2.mode);
      expect(step3.shouldPause, isTrue);
      expect(step3.mode, isA<SleepTimerOff>());
      expect(SleepTimerController.formatRemaining(step3.mode), isNull);
    });

    test('decrementTrack is a no-op for non-track-count modes', () {
      final countdown = SleepTimerController.startMinutes(10);
      final res = SleepTimerController.decrementTrack(countdown);
      expect(res.shouldPause, isFalse);
      expect(res.mode, same(countdown));
    });

    test('formatRemaining formats >= 1 hour durations as HH:MM:SS', () {
      const oneHour = SleepTimerCountdown(
        remainingMs: 3600 * 1000,
        totalMinutes: 60,
      );
      expect(SleepTimerController.formatRemaining(oneHour), '01:00:00');

      const twoHoursFive = SleepTimerCountdown(
        remainingMs: (2 * 3600 + 5 * 60 + 9) * 1000,
        totalMinutes: 125,
      );
      expect(SleepTimerController.formatRemaining(twoHoursFive), '02:05:09');

      const underHour = SleepTimerCountdown(
        remainingMs: 59 * 60 * 1000 + 5000,
        totalMinutes: 60,
      );
      expect(SleepTimerController.formatRemaining(underHour), '59:05');
    });

    test('SleepTimerStopAction round-trips keys with pausePlayback fallback', () {
      expect(
        SleepTimerStopAction.fromKey('pause'),
        SleepTimerStopAction.pausePlayback,
      );
      expect(
        SleepTimerStopAction.fromKey('stop_service'),
        SleepTimerStopAction.stopServiceAndClose,
      );
      expect(
        SleepTimerStopAction.fromKey('unknown'),
        SleepTimerStopAction.pausePlayback,
      );
    });
  });
}
