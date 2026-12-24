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

  static final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: _keyLengthBits,
  );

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

  static bool isLockedOut(int lockedUntilMs, {int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return lockedUntilMs > now;
  }

  static int remainingLockoutSeconds(int lockedUntilMs, {int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (lockedUntilMs <= now) return 0;
    return ((lockedUntilMs - now + 999) ~/ 1000);
  }

  static ({int attempts, int lockedUntilMs}) computeNextLockout(
    int currentFailures, {
    int? nowMs,
  }) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final next = currentFailures + 1;
    final lockedUntil = next >= maxFailedAttempts ? now + lockoutDurationMs : 0;
    return (attempts: next, lockedUntilMs: lockedUntil);
  }
}
