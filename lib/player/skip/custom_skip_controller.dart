import '../../core/config/app_config.dart';

enum SkipDirection {
  backward,
  forward,
}

class SkipBurstState {
  const SkipBurstState({
    required this.direction,
    required this.totalDeltaSeconds,
    required this.tapCount,
    required this.targetPositionMs,
    required this.timestampMs,
  });

  final SkipDirection direction;
  final int totalDeltaSeconds;
  final int tapCount;
  final int targetPositionMs;
  final int timestampMs;
}

class CustomSkipController {
  CustomSkipController({
    this.stackWindowMs = 900,
    this.smartRewindPauseThresholdMs = AppConstants.smartRewindPauseThresholdMs,
    this.smartRewindAmountMs = AppConstants.smartRewindAmountMs,
  });

  final int stackWindowMs;
  final int smartRewindPauseThresholdMs;
  final int smartRewindAmountMs;

  SkipBurstState? _lastBurst;

  SkipBurstState computeSkip({
    required SkipDirection direction,
    required int currentPositionMs,
    required int durationMs,
    required int backwardSeconds,
    required int forwardSeconds,
    required int nowMs,
  }) {
    final safeBackward = backwardSeconds.clamp(
      AppConstants.minSkipSeconds,
      AppConstants.maxSkipSeconds,
    );
    final safeForward = forwardSeconds.clamp(
      AppConstants.minSkipSeconds,
      AppConstants.maxSkipSeconds,
    );
    final stepSeconds =
        direction == SkipDirection.backward ? safeBackward : safeForward;
    final signedStepMs = direction == SkipDirection.backward
        ? -stepSeconds * 1000
        : stepSeconds * 1000;

    final prev = _lastBurst;
    final isStacking = prev != null &&
        prev.direction == direction &&
        (nowMs - prev.timestampMs) >= 0 &&
        (nowMs - prev.timestampMs) <= stackWindowMs;
    final totalDeltaSeconds =
        isStacking ? prev.totalDeltaSeconds + stepSeconds : stepSeconds;
    final tapCount = isStacking ? prev.tapCount + 1 : 1;

    final basePositionMs = isStacking ? prev.targetPositionMs : currentPositionMs;
    final rawTarget = basePositionMs + signedStepMs;
    final targetMs = durationMs > 0
        ? rawTarget.clamp(0, durationMs)
        : (rawTarget < 0 ? 0 : rawTarget);

    final state = SkipBurstState(
      direction: direction,
      totalDeltaSeconds: totalDeltaSeconds,
      tapCount: tapCount,
      targetPositionMs: targetMs,
      timestampMs: nowMs,
    );
    _lastBurst = state;
    return state;
  }

  int? computeSmartRewindTarget({
    required int currentPositionMs,
    required int pausedDurationMs,
    required bool enabled,
  }) {
    if (!enabled ||
        pausedDurationMs < smartRewindPauseThresholdMs ||
        currentPositionMs <= 0) {
      return null;
    }
    final target = currentPositionMs - smartRewindAmountMs;
    return target < 0 ? 0 : target;
  }

  void resetBurst() {
    _lastBurst = null;
  }
}
