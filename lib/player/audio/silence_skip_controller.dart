import 'dart:math' as math;

import '../../core/config/app_config.dart';
export '../../core/config/app_config.dart'
    show SkipSilenceConfig, SkipSilenceMode, SkipSilenceSensitivity;

/// Decision emitted by [SilenceSkipController.evaluateAudioAction] for audio
/// playback: either an instant smart-jump past a long silence interval or a
/// smooth speed ramp across a short pause.
class SilenceAudioAction {
  const SilenceAudioAction({
    this.jumpToMs,
    this.targetRate,
    this.savedDeltaMs = 0,
  });

  final int? jumpToMs;
  final double? targetRate;
  final int savedDeltaMs;

  bool get shouldJump => jumpToMs != null;
}

extension SkipSilenceConfigX on SkipSilenceConfig {
  SkipSilenceConfig normalized() => copyWith(
        minSilenceMs: minSilenceMs.clamp(300, 2000),
        retainedPauseMs: retainedPauseMs.clamp(100, 600),
        speechPaddingMs: speechPaddingMs.clamp(80, 300),
      );

  String get configHash {
    final n = normalized();
    return '${n.sensitivity.name}|${n.minSilenceMs}|${n.retainedPauseMs}|${n.speechPaddingMs}|${n.musicAware}';
  }

  Map<String, Object> toMap() {
    final n = normalized();
    return {
      'sensitivity': n.sensitivity.name,
      'minSilenceMs': n.minSilenceMs,
      'retainedPauseMs': n.retainedPauseMs,
      'speechPaddingMs': n.speechPaddingMs,
      'musicAware': n.musicAware,
    };
  }
}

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
  static const int seekCooldownMs = 400;
  static const int exitCooldownMs = 200;
  static const int decelerationWindowMs = 180;

  final List<SilenceInterval> _intervals = [];
  String? _lastConfigHash;
  int _cooldownUntilMs = 0;
  int? _lastPositionMs;
  bool _wasInSilence = false;

  int get intervalCount => _intervals.length;
  List<SilenceInterval> get intervals => List.unmodifiable(_intervals);
  String? get lastConfigHash => _lastConfigHash;
  bool get isInCooldown =>
      DateTime.now().millisecondsSinceEpoch < _cooldownUntilMs;

  bool isInCooldownAt(int nowMs) => nowMs < _cooldownUntilMs;

  void updateConfig(SkipSilenceConfig config) {
    _lastConfigHash = config.configHash;
  }

  void setConfigHash(String? hash) {
    _lastConfigHash = hash;
  }

  void notifySeek({int? nowMs}) {
    final t = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    _cooldownUntilMs = math.max(_cooldownUntilMs, t + seekCooldownMs);
    _lastPositionMs = null;
    _wasInSilence = false;
  }

  void notifyExitSilence({int? nowMs}) {
    final t = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    _cooldownUntilMs = math.max(_cooldownUntilMs, t + exitCooldownMs);
    _wasInSilence = false;
  }

  void clear() {
    _intervals.clear();
    _lastPositionMs = null;
    _wasInSilence = false;
    _cooldownUntilMs = 0;
  }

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

  /// Computes the target playback rate for [positionMs] given [baseSpeed]
  /// (clamped to `0.25..3.0`), applying:
  /// - seek/exit cooldowns
  /// - monotonic position guard (detects unexpected backward jumps)
  /// - smooth deceleration over [decelerationWindowMs] (180ms) before `endMs`
  double computeTargetRate({
    required int positionMs,
    required double baseSpeed,
    int? nowMs,
  }) {
    final t = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final clampedBase = baseSpeed.clamp(0.25, 3.0).toDouble();

    final prevPos = _lastPositionMs;
    if (prevPos != null && positionMs < prevPos - 150) {
      notifySeek(nowMs: t);
      _lastPositionMs = positionMs;
      return clampedBase;
    }
    _lastPositionMs = positionMs;

    if (t < _cooldownUntilMs) {
      return clampedBase;
    }

    final interval = findContaining(positionMs);
    if (interval == null) {
      if (_wasInSilence) {
        notifyExitSilence(nowMs: t);
      }
      return clampedBase;
    }

    _wasInSilence = true;
    final remainingMs = interval.endMs - positionMs;
    final fullSkipRate = computeSkipRate(clampedBase, remainingMs);
    if (remainingMs <= decelerationWindowMs) {
      final frac = (remainingMs / decelerationWindowMs).clamp(0.0, 1.0);
      return clampedBase + (fullSkipRate - clampedBase) * frac;
    }
    return fullSkipRate;
  }

  /// Evaluates the optimal skip-silence action for audio playback.
  ///
  /// - In [SkipSilenceMode.smartJump], silences with `remainingMs >= 1200ms`
  ///   trigger an instant jump to `interval.endMs - retainedPauseMs` (leaving
  ///   a natural breath), guarded by a 350ms anti-bounce cooldown.
  /// - Shorter silences (or [SkipSilenceMode.smoothRamp]) use the smooth speed
  ///   ramp so speech rhythm stays fluid.
  SilenceAudioAction evaluateAudioAction({
    required int positionMs,
    required double baseSpeed,
    required SkipSilenceConfig config,
    int? nowMs,
  }) {
    final t = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final clampedBase = baseSpeed.clamp(0.25, 3.0).toDouble();
    final cfg = config.normalized();

    if (t < _cooldownUntilMs) {
      return SilenceAudioAction(targetRate: clampedBase);
    }

    final interval = findContaining(positionMs);
    if (interval == null) {
      if (_wasInSilence) {
        notifyExitSilence(nowMs: t);
      }
      return SilenceAudioAction(targetRate: clampedBase);
    }

    final remainingMs = interval.endMs - positionMs;
    if (cfg.mode == SkipSilenceMode.smartJump && remainingMs >= 1200) {
      final targetMs = interval.endMs - cfg.retainedPauseMs;
      if (targetMs > positionMs + 300) {
        _cooldownUntilMs = math.max(_cooldownUntilMs, t + 350);
        _wasInSilence = false;
        return SilenceAudioAction(
          jumpToMs: targetMs,
          savedDeltaMs: targetMs - positionMs,
        );
      }
    }

    final rate = computeTargetRate(
      positionMs: positionMs,
      baseSpeed: clampedBase,
      nowMs: t,
    );
    return SilenceAudioAction(targetRate: rate);
  }

  /// Detects silence intervals from RMS windows in dBFS using an adaptive
  /// dual-timescale noise floor, Schmitt-trigger hysteresis, hangover, and
  /// optional voice-band ratio / ZCR features for music-aware suppression.
  static List<SilenceInterval> detectFromRmsWindows(
    List<({int timeMs, double db})> windows, {
    int windowMs = 40,
    int? minSilenceMs,
    int? leadPadMs,
    int? trailPadMs,
    SkipSilenceConfig? config,
    List<double>? voiceRatios,
    List<double>? zcrs,
  }) {
    if (windows.isEmpty) return const [];

    if (config == null) {
      return _detectLegacy(
        windows,
        windowMs: windowMs,
        minSilenceMs: minSilenceMs ?? 450,
        leadPadMs: leadPadMs ?? 120,
        trailPadMs: trailPadMs ?? 120,
      );
    }

    final cfg = config.normalized();
    final effectiveMinSilence = minSilenceMs ?? cfg.minSilenceMs;
    final padMs = math.max(cfg.speechPaddingMs, cfg.retainedPauseMs ~/ 2);
    final effectiveLeadPad = leadPadMs ?? padMs;
    final effectiveTrailPad = trailPadMs ?? padMs;

    final double enterOffsetDb;
    final double exitOffsetDb;
    final int hangoverMs;
    switch (cfg.sensitivity) {
      case SkipSilenceSensitivity.low:
        enterOffsetDb = 6.5;
        exitOffsetDb = 3.5;
        hangoverMs = 280;
        break;
      case SkipSilenceSensitivity.high:
        enterOffsetDb = 12.0;
        exitOffsetDb = 7.5;
        hangoverMs = 200;
        break;
      case SkipSilenceSensitivity.balanced:
        enterOffsetDb = 9.0;
        exitOffsetDb = 5.5;
        hangoverMs = 240;
        break;
    }

    // Rolling ~6s adaptive noise floor window
    final floorWindowMax = math.max(20, (6000 / windowMs).round());
    final floorHistory = <double>[];
    var noiseFloorDb = -48.0;
    var floorInitialized = false;

    // Music-aware sliding window (~2s)
    final musicWindowMax = math.max(10, (2000 / windowMs).round());
    final musicFlags = <bool>[];
    var musicTrueCount = 0;

    var isSpeech = false;
    var lastSpeechActiveMs = -1000000;

    final result = <SilenceInterval>[];
    int? runStartMs;
    var runEndMs = 0;

    void flushRun() {
      final start = runStartMs;
      if (start == null) return;
      if (runEndMs - start >= effectiveMinSilence) {
        final trimmedStart = start + effectiveLeadPad;
        final trimmedEnd = runEndMs - effectiveTrailPad;
        if (trimmedEnd - trimmedStart >= 120) {
          result.add(
            SilenceInterval(startMs: trimmedStart, endMs: trimmedEnd),
          );
        }
      }
      runStartMs = null;
    }

    for (var i = 0; i < windows.length; i++) {
      final w = windows[i];
      if (w.db.isFinite && w.db > -85.0) {
        floorHistory.add(w.db);
        if (floorHistory.length > floorWindowMax) {
          floorHistory.removeAt(0);
        }
      }
      if (floorHistory.length >= 10 && (!floorInitialized || i % 5 == 0)) {
        final sorted = List<double>.from(floorHistory)..sort();
        final p15Idx = ((sorted.length - 1) * 0.15).floor();
        final targetFloor = sorted[p15Idx].clamp(-75.0, -22.0);
        if (!floorInitialized) {
          noiseFloorDb = targetFloor;
          floorInitialized = true;
        } else {
          final alpha = targetFloor < noiseFloorDb ? 0.25 : 0.02;
          noiseFloorDb += alpha * (targetFloor - noiseFloorDb);
        }
      }

      final voiceRatio =
          (voiceRatios != null && i < voiceRatios.length) ? voiceRatios[i] : 0.7;
      final zcr = (zcrs != null && i < zcrs.length) ? zcrs[i] : 0.0;

      final aboveFloor = w.db > noiseFloorDb + 10.0;
      final hopLooksMusical = (aboveFloor || w.db > -35.0) && voiceRatio < 0.52;
      musicFlags.add(hopLooksMusical);
      if (hopLooksMusical) musicTrueCount++;
      if (musicFlags.length > musicWindowMax) {
        if (musicFlags.removeAt(0)) musicTrueCount--;
      }

      final musicActive = cfg.musicAware &&
          musicFlags.length >= math.min(20, musicWindowMax) &&
          (musicTrueCount / musicFlags.length) >= 0.45;

      if (musicActive) {
        isSpeech = true;
        lastSpeechActiveMs = w.timeMs;
        flushRun();
        continue;
      }

      final enterThreshold = (noiseFloorDb + enterOffsetDb).clamp(-60.0, -18.0);
      final exitThreshold = (noiseFloorDb + exitOffsetDb).clamp(-64.0, -22.0);
      final fricativeActive = zcr >= 0.14 && w.db >= exitThreshold - 2.5;

      if (!isSpeech) {
        if (w.db >= enterThreshold) {
          isSpeech = true;
          lastSpeechActiveMs = w.timeMs;
        }
      } else {
        if (w.db >= exitThreshold || fricativeActive) {
          lastSpeechActiveMs = w.timeMs;
        } else if (w.timeMs - lastSpeechActiveMs >= hangoverMs) {
          isSpeech = false;
        }
      }

      if (!isSpeech) {
        runStartMs ??= w.timeMs;
        runEndMs = w.timeMs + windowMs;
      } else {
        flushRun();
      }
    }

    flushRun();
    return result;
  }

  static List<SilenceInterval> _detectLegacy(
    List<({int timeMs, double db})> windows, {
    required int windowMs,
    required int minSilenceMs,
    required int leadPadMs,
    required int trailPadMs,
  }) {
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
