// FILE: security_service_test.dart
// PURPOSE: Unit tests for SecurityService covering all 3 operations
//   (generatePassword, estimatePasswordStrength, auditVault).
// COVERAGE PATTERN: Normal, Invalid, and Boundary cases (required for Milestone 2).
// HOW TO EXPLAIN: "Each test covers one category: Test 1 verifies healthy normal
//   behavior (score 100), Test 2 verifies invalid lengths and security issues
//   (reused, weak, missing 2FA), and Test 3 verifies exact boundaries (empty vault
//   null score and 180-day vs 181-day stale password threshold)."
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tudek/model/account.dart';
import 'package:tudek/model/audit.dart';
import 'package:tudek/model/totp.dart';
import 'package:tudek/model/vault.dart';
import 'package:tudek/service/security_service.dart';

void main() {
  const service = SecurityService();
  final now = DateTime.utc(2026, 10, 1);

  // TEST 1 (Normal Case):
  // Verifies password generation + strength scoring + auditing a fully secure vault.
  test(
    'Normal: generates password, scores strength, and audits healthy vault',
    () {
      // Arrange & Act 1: Generate a 16-char password using seeded Random(42) so test results are deterministic.
      final pw = service.generatePassword(length: 16, random: Random(42));
      // Assert 1: Generated password is 16 chars and rated Strong; literal 'password' is rated Weak.
      expect(pw.length, 16);
      expect(
        service.estimatePasswordStrength(pw).level,
        PasswordStrengthLevel.strong,
      );
      expect(
        service.estimatePasswordStrength('password').level,
        PasswordStrengthLevel.weak,
      );

      // Arrange 2: Build 1 healthy account (strong unique password + 2FA + updated today).
      final token = TotpToken(
        issuer: 'CADT',
        accountName: 'student',
        secretKeyBase32: 'JBSWY3DPEHPK3PXP',
      );
      final account = Account(
        id: 'a1',
        title: 'CADT Portal',
        usernameOrEmail: 'student@cadt.edu.kh',
        password: 'V@ultGrade#2026Secure!',
        totpToken: token,
        passwordUpdatedAt: now,
      );

      // Act 2 & Assert 2: Healthy vault scores 100/100 with 0 findings ("Fortress Grade").
      final vault = Vault(accounts: [account]);
      final report = service.auditVault(vault, now: now);
      expect(report.overallHealthScore, 100);
      expect(report.findings, isEmpty);
      expect(report.ratingLabel, 'Fortress Grade');
    },
  );

  // TEST 2 (Invalid Case):
  // Verifies out-of-range generator lengths throw ArgumentError, and bad vault states
  // trigger passwordReuse, weakPassword, and missingTotp findings.
  test(
    'Invalid: rejects bad length and detects reused, weak, and missing 2FA',
    () {
      // Check generator rejects lengths < 8 (7) and > 64 (65).
      expect(() => service.generatePassword(length: 7), throwsArgumentError);
      expect(() => service.generatePassword(length: 65), throwsArgumentError);

      // Arrange: Two accounts both using the weak password 'password'; Account B also has no 2FA.
      final token = TotpToken(
        issuer: 'GitHub',
        accountName: 'student',
        secretKeyBase32: 'JBSWY3DPEHPK3PXP',
      );
      final accounts = [
        Account(
          id: 'a1',
          title: 'Account A',
          usernameOrEmail: 'a',
          password: 'password',
          totpToken: token,
          passwordUpdatedAt: now,
        ),
        Account(
          id: 'a2',
          title: 'Account B',
          usernameOrEmail: 'b',
          password: 'password',
          passwordUpdatedAt: now,
        ),
      ];

      // Act & Assert 1: Audit must report all 3 issue types (reuse, weak, missing 2FA).
      final vault = Vault(accounts: accounts);
      final report = service.auditVault(vault, now: now);
      final types = report.findings.map((f) => f.type).toSet();
      expect(
        types,
        containsAll([
          AuditFindingType.passwordReuse,
          AuditFindingType.weakPassword,
          AuditFindingType.missingTotp,
        ]),
      );

      // Act & Assert 2: Matches Wireframe 4 & 12 scenario!
      // 1 strong account missing only 2FA -> deducts missingTotpPenalty (8) -> 100 - 8 = 92/100.
      final singleNo2FA = service.auditVault(
        Vault(
          accounts: [
            Account(
              id: 'a3',
              title: 'CADT Student Portal',
              usernameOrEmail: 'student@cadt.edu.kh',
              password: 'Strong#Unique99!',
              passwordUpdatedAt: now,
            ),
          ],
        ),
        now: now,
      );
      expect(singleNo2FA.overallHealthScore, 92);
      expect(singleNo2FA.findings.single.type, AuditFindingType.missingTotp);
    },
  );

  // TEST 3 (Boundary Case):
  // Verifies exact edge conditions: 0 accounts (null score) and 180 days vs 181 days password age.
  test(
    'Boundary: empty vault returns null score and 180 vs 181 days stale check',
    () {
      // Boundary 1: Empty vault (0 accounts) -> overallHealthScore must be null ("Not Assessed").
      final emptyReport = service.auditVault(
        const Vault(accounts: []),
        now: now,
      );
      expect(emptyReport.overallHealthScore, isNull);
      expect(emptyReport.ratingLabel, 'Not Assessed');

      // Boundary 2: Exact 180 days vs 181 days (stale rule uses strictly `> 180` days).
      final token = TotpToken(
        issuer: 'CADT',
        accountName: 'student',
        secretKeyBase32: 'JBSWY3DPEHPK3PXP',
      );
      final exact180 = Account(
        id: 'a1',
        title: 'Exact 180',
        usernameOrEmail: 'u',
        password: 'Unique#Strong99!',
        totpToken: token,
        passwordUpdatedAt: now.subtract(const Duration(days: 180)),
      );
      final over180 = Account(
        id: 'a2',
        title: 'Over 180',
        usernameOrEmail: 'u2',
        password: 'Another#Strong88!',
        totpToken: token,
        passwordUpdatedAt: now.subtract(const Duration(days: 181)),
      );

      // Assert: Only 'Over 180' triggers stalePassword; 'Exact 180' passes cleanly.
      final report = service.auditVault(
        Vault(accounts: [exact180, over180]),
        now: now,
      );
      expect(report.findings.length, 1);
      expect(report.findings.single.type, AuditFindingType.stalePassword);
      expect(report.findings.single.affectedAccountTitles, ['Over 180']);
    },
  );
}
