sealed class SleepTimerMode {
  const SleepTimerMode();
}

class SleepTimerOff extends SleepTimerMode {
  const SleepTimerOff();
}

class SleepTimerCountdown extends SleepTimerMode {
  const SleepTimerCountdown({
    required this.remainingMs,
    required this.totalMinutes,
  });

  final int remainingMs;
  final int totalMinutes;
}

class SleepTimerEndOfVideo extends SleepTimerMode {
  const SleepTimerEndOfVideo();
}

class SleepTimerController {
  const SleepTimerController._();

  static const int fadeOutDurationMs = 10000;

  static SleepTimerMode startMinutes(int minutes) {
    if (minutes <= 0) return const SleepTimerOff();
    return SleepTimerCountdown(
      remainingMs: minutes * 60000,
      totalMinutes: minutes,
    );
  }

  static SleepTimerMode startEndOfVideo() => const SleepTimerEndOfVideo();

  static double computeFadeMultiplier(
    SleepTimerMode mode, {
    required bool fadeOutEnabled,
  }) {
    if (!fadeOutEnabled || mode is! SleepTimerCountdown) return 1.0;
    if (mode.remainingMs >= fadeOutDurationMs) return 1.0;
    if (mode.remainingMs <= 0) return 0.0;
    return (mode.remainingMs / fadeOutDurationMs).clamp(0.0, 1.0);
  }

  static ({SleepTimerMode mode, bool shouldPause}) tick(
    SleepTimerMode mode,
    int elapsedMs,
  ) {
    if (mode is! SleepTimerCountdown) {
      return (mode: mode, shouldPause: false);
    }
    final safeElapsed = elapsedMs < 0 ? 0 : elapsedMs;
    final next = mode.remainingMs - safeElapsed;
    if (next <= 0) {
      return (mode: const SleepTimerOff(), shouldPause: true);
    }
    return (
      mode: SleepTimerCountdown(
        remainingMs: next,
        totalMinutes: mode.totalMinutes,
      ),
      shouldPause: false,
    );
  }

  static bool shouldPauseOnVideoEnd(SleepTimerMode mode) =>
      mode is SleepTimerEndOfVideo;

  static String? formatRemaining(SleepTimerMode mode) {
    switch (mode) {
      case SleepTimerOff():
        return null;
      case SleepTimerEndOfVideo():
        return 'END';
      case SleepTimerCountdown(:final remainingMs):
        final totalSec = (remainingMs ~/ 1000) < 0 ? 0 : (remainingMs ~/ 1000);
        final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
        final secs = (totalSec % 60).toString().padLeft(2, '0');
        return '$mins:$secs';
    }
  }
}
