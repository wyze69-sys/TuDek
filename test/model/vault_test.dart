// FILE: vault_test.dart
// PURPOSE: Unit tests for Vault aggregation/queries and SecurityAuditReport invariants.
// COVERAGE PATTERN: Normal aggregation & query behavior + Invalid score invariant.
// HOW TO EXPLAIN: "This file tests our Vault container (lookup, search, and
//   missing-2FA filtering) and confirms SecurityAuditReport refuses to give a
//   fake numeric score when 0 accounts were analyzed."
import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/audit.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/model/vault.dart';

void main() {
  final now = DateTime.utc(2026, 3, 1);

  // TEST 1 (Normal Case - Aggregation & Queries):
  // Arrange: Build a Vault with 2 accounts: acc1 (has 2FA, "CADT Portal") and
  // acc2 (no 2FA, "Wi-Fi").
  // Act & Assert: Verify all 4 Vault read/query operations return expected results.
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
    expect(vault.isEmpty, isFalse); // Vault has 2 accounts
    expect(
      vault.findById('a1')?.has2FA,
      isTrue,
    ); // Found acc1 by ID and confirmed 2FA
    expect(vault.search('cadt'), [
      acc1,
    ]); // Lowercase 'cadt' matches 'CADT Portal'
    expect(vault.accountsWithout2FA, [acc2]); // Only acc2 lacks 2FA
  });

  // TEST 2 (Invalid Case - Empty Report Invariant):
  // Proves SecurityAuditReport rejects overallHealthScore: 100 when totalAccountsAnalyzed == 0
  // because an empty vault must be null ("Not Assessed").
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
