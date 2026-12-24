import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/totp.dart';

void main() {
  final now = DateTime.utc(2026, 3, 1);

  test('rejects invalid Account and TotpToken inputs', () {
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

    expect(
      () => TotpToken(
        issuer: 'CADT',
        accountName: 'student',
        secretKeyBase32: 'INVALID*01',
      ),
      throwsFormatException,
    );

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

  test('TotpToken normalizes lowercase and spaced Base32 secrets', () {
    final token = TotpToken(
      issuer: 'GitHub',
      accountName: 'student@cadt.edu.kh',
      secretKeyBase32: 'jbsw y3dp-ehpk=3pxp',
    );
    expect(token.secretKeyBase32, 'JBSWY3DPEHPK3PXP');
  });
}
