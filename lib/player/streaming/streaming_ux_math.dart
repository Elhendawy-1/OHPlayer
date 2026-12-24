class StreamingUxMath {
  const StreamingUxMath._();

  static int? computeEndsAtEpochMs({
    required int nowEpochMs,
    required int positionMs,
    required int durationMs,
    required double playbackSpeed,
  }) {
    if (durationMs <= 0) return null;
    final speed =
        (!playbackSpeed.isFinite || playbackSpeed < 0.25) ? 0.25 : playbackSpeed;
    final remainingMs =
        (durationMs - positionMs) < 0 ? 0 : (durationMs - positionMs);
    final realRemainingMs = (remainingMs / speed).round();
    return nowEpochMs + realRemainingMs;
  }

  static bool shouldShowSkipIntro({
    required int positionMs,
    required int durationMs,
    required int introEndSec,
  }) {
    if (introEndSec <= 0 || durationMs <= 0) return false;
    final introEndMs = introEndSec * 1000;
    if (introEndMs >= durationMs) return false;
    return positionMs >= 0 && positionMs < introEndMs;
  }

  static bool shouldShowNextEpisode({
    required int positionMs,
    required int durationMs,
    required bool hasNextEpisode,
    int outroThresholdSec = 90,
  }) {
    if (!hasNextEpisode || durationMs <= 0) return false;
    final remainingMs = durationMs - positionMs;
    final safeThresholdSec = outroThresholdSec < 10 ? 10 : outroThresholdSec;
    final thresholdMs = safeThresholdSec * 1000;
    return remainingMs >= 0 && remainingMs <= thresholdMs;
  }
}
