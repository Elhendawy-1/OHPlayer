class ABRepeatState {
  const ABRepeatState({
    this.pointAMs,
    this.pointBMs,
  });

  final int? pointAMs;
  final int? pointBMs;

  bool get isActive =>
      pointAMs != null && pointBMs != null && pointBMs! > pointAMs!;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ABRepeatState &&
          pointAMs == other.pointAMs &&
          pointBMs == other.pointBMs;

  @override
  int get hashCode => Object.hash(pointAMs, pointBMs);
}

class ABRepeatController {
  const ABRepeatController._();

  static const int minSpanMs = 500;

  static ABRepeatState setPointA(
    ABRepeatState current,
    int posMs, {
    int? durationMs,
  }) {
    final maxMs = (durationMs != null && durationMs > 0) ? durationMs : null;
    final rawA = posMs < 0 ? 0 : posMs;
    final safeA = maxMs != null ? rawA.clamp(0, maxMs) : rawA;
    final existingB = current.pointBMs;
    final validB =
        (existingB != null && existingB >= safeA + minSpanMs) ? existingB : null;
    return ABRepeatState(pointAMs: safeA, pointBMs: validB);
  }

  static ABRepeatState setPointB(
    ABRepeatState current,
    int posMs, {
    int? durationMs,
  }) {
    final maxMs = (durationMs != null && durationMs > 0) ? durationMs : null;
    final rawPos = posMs < 0 ? 0 : posMs;
    final safePos = maxMs != null ? rawPos.clamp(0, maxMs) : rawPos;
    final existingA = current.pointAMs;
    if (existingA == null) {
      final rawB = safePos < 1000 ? 1000 : safePos;
      final safeB = maxMs != null ? rawB.clamp(0, maxMs) : rawB;
      return ABRepeatState(pointAMs: 0, pointBMs: safeB);
    }
    var a = safePos < existingA ? safePos : existingA;
    var b = safePos < existingA ? existingA : safePos;
    if (b - a < minSpanMs) {
      b = a + minSpanMs;
      if (maxMs != null && b > maxMs) {
        b = maxMs;
        a = (b - minSpanMs).clamp(0, maxMs);
      }
    }
    return ABRepeatState(pointAMs: a, pointBMs: b);
  }

  static ABRepeatState clear() => const ABRepeatState();

  static int? shouldLoopBack(ABRepeatState state, int currentPosMs) {
    if (!state.isActive) return null;
    final pointB = state.pointBMs;
    if (pointB == null) return null;
    return currentPosMs >= pointB ? state.pointAMs : null;
  }
}
