import 'package:flutter_test/flutter_test.dart';
import 'package:oh_player/core/security/vault_pin_crypto.dart';

void main() {
  group('VaultPinCrypto', () {
    test('hashPin produces unique salted hashes and verifyPin matches', () async {
      final h1 = await VaultPinCrypto.hashPin('1234');
      final h2 = await VaultPinCrypto.hashPin('1234');
      expect(h1, isNot(equals(h2)));
      expect(h1.split(':').length, 2);
      expect(await VaultPinCrypto.verifyPin('1234', h1), isTrue);
      expect(await VaultPinCrypto.verifyPin('1234', h2), isTrue);
      expect(await VaultPinCrypto.verifyPin('9999', h1), isFalse);
      expect(await VaultPinCrypto.verifyPin('12', h1), isFalse);
      expect(await VaultPinCrypto.verifyPin('abcd', h1), isFalse);
      expect(await VaultPinCrypto.verifyPin('1234', null), isFalse);
    });

    test('hashPin rejects non-4-digit input', () async {
      expect(() => VaultPinCrypto.hashPin('12'), throwsArgumentError);
    });

    test('lockout triggers after 5 failed attempts', () {
      const now = 1000000;
      var result = VaultPinCrypto.computeNextLockout(0, nowMs: now);
      expect(result.attempts, 1);
      expect(result.lockedUntilMs, 0);

      result = VaultPinCrypto.computeNextLockout(4, nowMs: now);
      expect(result.attempts, 5);
      expect(result.lockedUntilMs, now + VaultPinCrypto.lockoutDurationMs);
      expect(VaultPinCrypto.isLockedOut(result.lockedUntilMs, nowMs: now), isTrue);
      expect(
        VaultPinCrypto.remainingLockoutSeconds(result.lockedUntilMs, nowMs: now),
        30,
      );
      expect(
        VaultPinCrypto.isLockedOut(
          result.lockedUntilMs,
          nowMs: now + VaultPinCrypto.lockoutDurationMs,
        ),
        isFalse,
      );
    });
  });
}
