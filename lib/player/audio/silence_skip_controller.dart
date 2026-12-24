import 'dart:math' as math;

class SilenceInterval {
  const SilenceInterval({
    required this.startMs,
    required this.endMs,
  });

  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SilenceInterval &&
          startMs == other.startMs &&
          endMs == other.endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);

  @override
  String toString() => 'SilenceInterval($startMs..$endMs)';
}

/// Maintains sorted, merged silence intervals detected from offline audio RMS
/// analysis so video playback can smoothly ramp speed through silent pauses
/// while preserving 100% A/V lip sync.
class SilenceSkipController {
  final List<SilenceInterval> _intervals = [];

  int get intervalCount => _intervals.length;
  List<SilenceInterval> get intervals => List.unmodifiable(_intervals);

  void clear() => _intervals.clear();

  void addIntervals(Iterable<SilenceInterval> incoming) {
    final valid = incoming.where((i) => i.endMs > i.startMs && i.startMs >= 0);
    if (valid.isEmpty) return;
    _intervals.addAll(valid);
    _intervals.sort((a, b) {
      final cmp = a.startMs.compareTo(b.startMs);
      return cmp != 0 ? cmp : a.endMs.compareTo(b.endMs);
    });
    final merged = <SilenceInterval>[];
    for (final current in _intervals) {
      if (merged.isEmpty) {
        merged.add(current);
      } else {
        final prev = merged.last;
        if (current.startMs <= prev.endMs + 80) {
          merged[merged.length - 1] = SilenceInterval(
            startMs: prev.startMs,
            endMs: math.max(prev.endMs, current.endMs),
          );
        } else {
          merged.add(current);
        }
      }
    }
    _intervals
      ..clear()
      ..addAll(merged);
  }

  /// Binary search returning the silence interval containing [positionMs], or
  /// `null` if [positionMs] is inside speech.
  SilenceInterval? findContaining(int positionMs) {
    var lo = 0;
    var hi = _intervals.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final item = _intervals[mid];
      if (positionMs < item.startMs) {
        hi = mid - 1;
      } else if (positionMs >= item.endMs) {
        lo = mid + 1;
      } else {
        return item;
      }
    }
    return null;
  }

  static double computeSkipRate(double baseSpeed, int remainingMs) {
    if (remainingMs >= 2000) {
      return (baseSpeed * 3.5).clamp(3.0, 4.0);
    }
    return (baseSpeed * 3.0).clamp(2.5, 3.5);
  }

  /// Detects silence intervals from 40ms RMS windows in dBFS using an adaptive
  /// noise floor so studio recordings and noisy-room lectures both skip pauses
  /// reliably without clipping speech syllables.
  static List<SilenceInterval> detectFromRmsWindows(
    List<({int timeMs, double db})> windows, {
    int windowMs = 40,
    int minSilenceMs = 450,
    int leadPadMs = 120,
    int trailPadMs = 120,
  }) {
    if (windows.isEmpty) return const [];

    final nonZero = windows
        .map((w) => w.db)
        .where((db) => db > -80.0 && db.isFinite)
        .toList()
      ..sort();

    double thresholdDb = -32.0;
    if (nonZero.length >= 10) {
      final floorIdx = ((nonZero.length - 1) * 0.15).round();
      final speechIdx = ((nonZero.length - 1) * 0.85).round();
      final floorDb = nonZero[floorIdx];
      final speechDb = nonZero[speechIdx];
      if (speechDb - floorDb >= 12.0) {
        thresholdDb = (floorDb + 7.0).clamp(-36.0, -24.0);
        if (thresholdDb > speechDb - 8.0) {
          thresholdDb = (speechDb - 8.0).clamp(-38.0, -24.0);
        }
      }
    }

    final result = <SilenceInterval>[];
    int? runStartMs;
    var runEndMs = 0;

    void flushRun() {
      final start = runStartMs;
      if (start == null) return;
      final rawDuration = runEndMs - start;
      if (rawDuration >= minSilenceMs) {
        final trimmedStart = start + leadPadMs;
        final trimmedEnd = runEndMs - trailPadMs;
        if (trimmedEnd - trimmedStart >= 180) {
          result.add(
            SilenceInterval(startMs: trimmedStart, endMs: trimmedEnd),
          );
        }
      }
      runStartMs = null;
    }

    for (final w in windows) {
      if (w.db <= thresholdDb) {
        runStartMs ??= w.timeMs;
        runEndMs = w.timeMs + windowMs;
      } else {
        flushRun();
      }
    }
    flushRun();
    return result;
  }
}
