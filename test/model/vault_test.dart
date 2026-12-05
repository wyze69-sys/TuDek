import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/audit.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/model/vault.dart';

void main() {
  final now = DateTime.utc(2026, 3, 1);

  test('Vault aggregates accounts, searches, and finds missing 2FA', () {
    final token = TotpToken(
      issuer: 'CADT',
      accountName: 'student@cadt.edu.kh',
      secretKeyBase32: 'JBSWY3DPEHPK3PXP',
    );
    final acc1 = Account(
      id: 'a1',
      title: 'CADT Portal',
      usernameOrEmail: 'student@cadt.edu.kh',
      password: 'StrongPassword!2026',
      totpToken: token,
      passwordUpdatedAt: now,
    );
    final acc2 = Account(
      id: 'a2',
      title: 'Wi-Fi',
      usernameOrEmail: 'student',
      password: 'CampusWifi#2026',
      passwordUpdatedAt: now,
    );

    final vault = Vault(accounts: [acc1, acc2]);
    expect(vault.isEmpty, isFalse);
    expect(vault.findById('a1')?.has2FA, isTrue);
    expect(vault.search('cadt'), [acc1]);
    expect(vault.accountsWithout2FA, [acc2]);
  });

  test('SecurityAuditReport enforces empty vs assessed score invariant', () {
    expect(
      () => SecurityAuditReport(
        auditDate: now,
        totalAccountsAnalyzed: 0,
        overallHealthScore: 100,
        findings: const [],
      ),
      throwsArgumentError,
    );
  });
}
