enum SleepTimerStopAction {
  pausePlayback('pause'),
  stopServiceAndClose('stop_service');

  const SleepTimerStopAction(this.key);
  final String key;

  static SleepTimerStopAction fromKey(String? key) {
    return SleepTimerStopAction.values.firstWhere(
      (e) => e.key == key,
      orElse: () => SleepTimerStopAction.pausePlayback,
    );
  }
}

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

class SleepTimerTrackCount extends SleepTimerMode {
  const SleepTimerTrackCount({
    required this.remainingTracks,
    required this.totalTracks,
  });

  final int remainingTracks;
  final int totalTracks;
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

  static SleepTimerMode startTrackCount(int tracks) {
    if (tracks <= 0) return const SleepTimerOff();
    return SleepTimerTrackCount(
      remainingTracks: tracks,
      totalTracks: tracks,
    );
  }

  static ({SleepTimerMode mode, bool shouldPause}) decrementTrack(
    SleepTimerMode mode,
  ) {
    if (mode is! SleepTimerTrackCount) {
      return (mode: mode, shouldPause: false);
    }
    final next = mode.remainingTracks - 1;
    if (next <= 0) {
      return (mode: const SleepTimerOff(), shouldPause: true);
    }
    return (
      mode: SleepTimerTrackCount(
        remainingTracks: next,
        totalTracks: mode.totalTracks,
      ),
      shouldPause: false,
    );
  }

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
      case SleepTimerTrackCount(:final remainingTracks):
        return '${remainingTracks}T';
      case SleepTimerCountdown(:final remainingMs):
        final totalSec = (remainingMs ~/ 1000) < 0 ? 0 : (remainingMs ~/ 1000);
        if (totalSec >= 3600) {
          final hours = (totalSec ~/ 3600).toString().padLeft(2, '0');
          final mins = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
          final secs = (totalSec % 60).toString().padLeft(2, '0');
          return '$hours:$mins:$secs';
        }
        final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
        final secs = (totalSec % 60).toString().padLeft(2, '0');
        return '$mins:$secs';
    }
  }
}
