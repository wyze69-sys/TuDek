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

  test(
    'Normal: generates password, scores strength, and audits healthy vault',
    () {
      final pw = service.generatePassword(length: 16, random: Random(42));

      expect(pw.length, 16);
      expect(
        service.estimatePasswordStrength(pw).level,
        PasswordStrengthLevel.strong,
      );
      expect(
        service.estimatePasswordStrength('password').level,
        PasswordStrengthLevel.weak,
      );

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

      final vault = Vault(accounts: [account]);
      final report = service.auditVault(vault, now: now);
      expect(report.overallHealthScore, 100);
      expect(report.findings, isEmpty);
      expect(report.ratingLabel, 'Fortress Grade');
    },
  );

  test(
    'Invalid: rejects bad length and detects reused, weak, and missing 2FA',
    () {
      expect(() => service.generatePassword(length: 7), throwsArgumentError);
      expect(() => service.generatePassword(length: 65), throwsArgumentError);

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

  test(
    'Boundary: empty vault returns null score and 180 vs 181 days stale check',
    () {
      final emptyReport = service.auditVault(
        const Vault(accounts: []),
        now: now,
      );
      expect(emptyReport.overallHealthScore, isNull);
      expect(emptyReport.ratingLabel, 'Not Assessed');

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

      final report = service.auditVault(
        Vault(accounts: [exact180, over180]),
        now: now,
      );
      expect(report.findings.length, 1);
      expect(report.findings.single.type, AuditFindingType.stalePassword);
      expect(report.findings.single.affectedAccountTitles, ['Over 180']);
    },
  );

  test('generatePassword omits symbols when includeSymbols is false', () {
    final pw = service.generatePassword(length: 14, includeSymbols: false);
    expect(pw.length, 14);
    expect(RegExp(r'^[A-Za-z0-9]+$').hasMatch(pw), isTrue);
  });
}
