// FILE: account_test.dart
// PURPOSE: Unit tests verifying Account and TotpToken validation rules and
//   Account -> TotpToken composition behavior.
// COVERAGE PATTERN: Invalid input rejection + Normal composition behavior.
// HOW TO EXPLAIN: "These tests prove two things: invalid account or 2FA inputs
//   are blocked immediately with clear exceptions, and Account.has2FA accurately
//   tracks whether a TotpToken is attached."
import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/totp.dart';

void main() {
  final now = DateTime.utc(2026, 3, 1);

  // TEST 1 (Invalid Cases): Proves constructors validate their own invariants
  // so corrupted data can never enter the Vault.
  test('rejects invalid Account and TotpToken inputs', () {
    // Case 1A: Empty account id ('') -> must throw ArgumentError.
    expect(
      () => Account(
        id: '',
        title: 'Portal',
        usernameOrEmail: 'student@cadt.edu.kh',
        password: 'secret',
        passwordUpdatedAt: now,
      ),
      throwsArgumentError,
    );

    // Case 1B: Empty password ('') -> must throw ArgumentError.
    expect(
      () => Account(
        id: 'a1',
        title: 'Portal',
        usernameOrEmail: 'student@cadt.edu.kh',
        password: '',
        passwordUpdatedAt: now,
      ),
      throwsArgumentError,
    );

    // Case 1C: Secret key 'INVALID*01' contains '*', '0', '1' (not Base32 A-Z/2-7)
    // -> must throw FormatException from normalizeTotpSecretBase32.
    expect(
      () => TotpToken(
        issuer: 'CADT',
        accountName: 'student',
        secretKeyBase32: 'INVALID*01',
      ),
      throwsFormatException,
    );

    // Case 1D: Unsupported TOTP period (45s instead of 30s or 60s)
    // -> must throw ArgumentError.
    expect(
      () => TotpToken(
        issuer: 'CADT',
        accountName: 'student',
        secretKeyBase32: 'JBSWY3DPEHPK3PXP',
        periodSeconds: 45,
      ),
      throwsArgumentError,
    );
  });

  // TEST 2 (Normal Case - Composition):
  // Arrange: Build one Account without totpToken and one Account with a TotpToken.
  // Act & Assert: Verify has2FA returns false for the first and true for the second.
  test('Account tracks embedded 2FA token state via has2FA', () {
    final without2FA = Account(
      id: 'a1',
      title: 'CADT Student Portal',
      usernameOrEmail: 'student@cadt.edu.kh',
      password: 'V@ultPassword!99',
      passwordUpdatedAt: now,
    );
    final with2FA = Account(
      id: 'a1',
      title: 'CADT Student Portal',
      usernameOrEmail: 'student@cadt.edu.kh',
      password: 'V@ultPassword!99',
      totpToken: TotpToken(
        issuer: 'CADT',
        accountName: 'student@cadt.edu.kh',
        secretKeyBase32: 'JBSWY3DPEHPK3PXP',
      ),
      passwordUpdatedAt: now,
    );

    expect(without2FA.has2FA, isFalse);
    expect(with2FA.has2FA, isTrue);
  });
}
