import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

class VaultPinCrypto {
  const VaultPinCrypto._();

  static const int maxFailedAttempts = 5;
  static const int lockoutDurationMs = 30000;
  static const int _iterations = 65536;
  static const int _keyLengthBits = 256;
  static const int _saltBytes = 16;
  static const int _derivedKeyBytes = _keyLengthBits ~/ 8;

  static final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: _keyLengthBits,
  );

  /// Process-lifetime monotonic clock guarding against forward wall-clock
  /// manipulation during an active PIN lockout.
  static final Stopwatch _monotonicWatch = Stopwatch()..start();
  static int _monotonicLockedUntilMs = 0;

  static int get currentMonotonicMs => _monotonicWatch.elapsedMilliseconds;
  static int get activeMonotonicLockedUntilMs => _monotonicLockedUntilMs;

  /// Arms the monotonic lockout timer for [durationMs]. When [monotonicNowMs]
  /// is omitted, updates the process-level monotonic deadline and returns it.
  static int armMonotonicLockout({
    int durationMs = lockoutDurationMs,
    int? monotonicNowMs,
  }) {
    final safeDuration = durationMs < 0 ? 0 : durationMs;
    final monoNow = monotonicNowMs ?? currentMonotonicMs;
    final deadline = monoNow + safeDuration;
    if (monotonicNowMs == null && deadline > _monotonicLockedUntilMs) {
      _monotonicLockedUntilMs = deadline;
    }
    return deadline;
  }

  /// Clears the process-level monotonic lockout deadline (called on successful
  /// unlock or PIN reset).
  static void clearMonotonicLockout() {
    _monotonicLockedUntilMs = 0;
  }

  /// Validates that [storedHash] is a well-formed `base64(salt):base64(key)`
  /// PBKDF2-HMAC-SHA256 entry with exact expected byte lengths.
  static bool isValidStoredHashFormat(String? storedHash) {
    if (storedHash == null || storedHash.trim().isEmpty) return false;
    final parts = storedHash.split(':');
    if (parts.length != 2) return false;
    try {
      final salt = base64Decode(parts[0]);
      final derived = base64Decode(parts[1]);
      return salt.length == _saltBytes && derived.length == _derivedKeyBytes;
    } catch (_) {
      return false;
    }
  }

  static Future<String> hashPin(String pin) async {
    final clean = pin.replaceAll(RegExp(r'\D'), '');
    if (clean.length != 4) {
      throw ArgumentError('PIN must be 4 digits');
    }
    final rng = Random.secure();
    final salt = List<int>.generate(_saltBytes, (_) => rng.nextInt(256));
    final secretKey = await _pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(clean)),
      nonce: salt,
    );
    final derived = await secretKey.extractBytes();
    return '${base64Encode(salt)}:${base64Encode(derived)}';
  }

  static Future<bool> verifyPin(String input, String? storedHash) async {
    if (storedHash == null ||
        storedHash.trim().isEmpty ||
        input.length != 4 ||
        !RegExp(r'^\d{4}$').hasMatch(input)) {
      return false;
    }
    final parts = storedHash.split(':');
    if (parts.length != 2) return false;
    try {
      final salt = base64Decode(parts[0]);
      final expected = base64Decode(parts[1]);
      final secretKey = await _pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(input)),
        nonce: salt,
      );
      final actual = await secretKey.extractBytes();
      return constantTimeEquals(expected, actual);
    } catch (_) {
      return false;
    }
  }

  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Computes remaining lockout milliseconds taking the stronger of wall-clock
  /// [lockedUntilMs] and monotonic stopwatch lockout deadline so advancing the
  /// system clock forward cannot bypass an active lockout.
  static int remainingLockoutMs(
    int lockedUntilMs, {
    int? nowMs,
    int? monotonicLockedUntilMs,
    int? monotonicNowMs,
  }) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final wallRemaining = lockedUntilMs > now ? (lockedUntilMs - now) : 0;

    var monoRemaining = 0;
    if (monotonicLockedUntilMs != null) {
      final monoNow = monotonicNowMs ?? currentMonotonicMs;
      if (monotonicLockedUntilMs > monoNow) {
        monoRemaining = monotonicLockedUntilMs - monoNow;
      }
    } else if (nowMs == null && _monotonicLockedUntilMs > 0) {
      final monoNow = monotonicNowMs ?? currentMonotonicMs;
      if (_monotonicLockedUntilMs > monoNow) {
        monoRemaining = _monotonicLockedUntilMs - monoNow;
      } else {
        _monotonicLockedUntilMs = 0;
      }
    }

    return wallRemaining > monoRemaining ? wallRemaining : monoRemaining;
  }

  static bool isLockedOut(
    int lockedUntilMs, {
    int? nowMs,
    int? monotonicLockedUntilMs,
    int? monotonicNowMs,
  }) {
    return remainingLockoutMs(
          lockedUntilMs,
          nowMs: nowMs,
          monotonicLockedUntilMs: monotonicLockedUntilMs,
          monotonicNowMs: monotonicNowMs,
        ) >
        0;
  }

  static int remainingLockoutSeconds(
    int lockedUntilMs, {
    int? nowMs,
    int? monotonicLockedUntilMs,
    int? monotonicNowMs,
  }) {
    final remMs = remainingLockoutMs(
      lockedUntilMs,
      nowMs: nowMs,
      monotonicLockedUntilMs: monotonicLockedUntilMs,
      monotonicNowMs: monotonicNowMs,
    );
    if (remMs <= 0) return 0;
    return (remMs + 999) ~/ 1000;
  }

  static ({int attempts, int lockedUntilMs}) computeNextLockout(
    int currentFailures, {
    int? nowMs,
  }) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final next = currentFailures + 1;
    final lockedUntil = next >= maxFailedAttempts ? now + lockoutDurationMs : 0;
    if (nowMs == null && lockedUntil > 0) {
      armMonotonicLockout(durationMs: lockoutDurationMs);
    }
    return (attempts: next, lockedUntilMs: lockedUntil);
  }
}
