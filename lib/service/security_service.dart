import 'dart:math';

import '../model/account.dart';
import '../model/audit.dart';
import '../model/vault.dart';

enum PasswordStrengthLevel { weak, fair, good, strong }

class PasswordStrengthResult {
  final int score;
  final PasswordStrengthLevel level;

  const PasswordStrengthResult(this.score, this.level);
}

class SecurityService {
  static const int staleDays = 180;
  static const _weakWords = {
    'password',
    '123456',
    '12345678',
    'qwerty',
    'admin',
    'cadt',
    'student',
  };

  const SecurityService();

  String generatePassword({
    int length = 16,
    bool includeSymbols = true,
    Random? random,
  }) {
    if (length < 8 || length > 64) {
      throw ArgumentError('Password length must be between 8 and 64.');
    }
    final rng = random ?? Random.secure();
    final pools = [
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
      'abcdefghijklmnopqrstuvwxyz',
      '0123456789',
      if (includeSymbols) '!@#\$%^&*()-_=+',
    ];
    final allChars = pools.join();
    final chars = [for (final p in pools) p[rng.nextInt(p.length)]];
    while (chars.length < length) {
      chars.add(allChars[rng.nextInt(allChars.length)]);
    }
    chars.shuffle(rng);
    return chars.join();
  }

  PasswordStrengthResult estimatePasswordStrength(String password) {
    if (password.isEmpty) {
      return const PasswordStrengthResult(0, PasswordStrengthLevel.weak);
    }

    final lower = password.toLowerCase();
    if (_weakWords.contains(lower)) {
      return const PasswordStrengthResult(10, PasswordStrengthLevel.weak);
    }

    int score = (password.length * 4).clamp(0, 50);
    if (RegExp(r'[a-z]').hasMatch(password)) score += 10;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 15;
    if (RegExp(r'[0-9]').hasMatch(password)) score += 10;
    if (RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) score += 15;
    if (password.length < 8) score = score.clamp(0, 30);
    if (_weakWords.any(lower.contains)) score = (score - 30).clamp(0, 100);

    final level = score < 40
        ? PasswordStrengthLevel.weak
        : score < 65
        ? PasswordStrengthLevel.fair
        : score < 85
        ? PasswordStrengthLevel.good
        : PasswordStrengthLevel.strong;

    return PasswordStrengthResult(score.clamp(0, 100), level);
  }

  SecurityAuditReport auditVault(Vault vault, {required DateTime now}) {
    final accounts = vault.accounts;
    if (accounts.isEmpty) {
      return SecurityAuditReport(
        auditDate: now,
        totalAccountsAnalyzed: 0,
        overallHealthScore: null,
        findings: const [],
      );
    }

    final findings = <AuditFinding>[];
    int penalty = 0;

    final byPassword = <String, List<Account>>{};
    for (final a in accounts) {
      byPassword.putIfAbsent(a.password, () => []).add(a);
    }
    for (final group in byPassword.values.where((g) => g.length >= 2)) {
      penalty += group.length * 16;
      findings.add(
        AuditFinding(
          type: AuditFindingType.passwordReuse,
          severity: AuditSeverity.critical,
          affectedAccountTitles: group.map((a) => a.title).toList(),
          summary: '${group.length} accounts share the same password.',
        ),
      );
    }

    for (final a in accounts) {
      if (estimatePasswordStrength(a.password).score < 50) {
        penalty += 15;
        findings.add(
          AuditFinding(
            type: AuditFindingType.weakPassword,
            severity: AuditSeverity.high,
            affectedAccountTitles: [a.title],
            summary: '${a.title} has a weak password.',
          ),
        );
      }

      if (!a.has2FA) {
        penalty += 8;
        findings.add(
          AuditFinding(
            type: AuditFindingType.missingTotp,
            severity: AuditSeverity.medium,
            affectedAccountTitles: [a.title],
            summary: '${a.title} does not have 2FA enabled.',
          ),
        );
      }

      if (now.difference(a.passwordUpdatedAt) >
          const Duration(days: staleDays)) {
        penalty += 4;
        findings.add(
          AuditFinding(
            type: AuditFindingType.stalePassword,
            severity: AuditSeverity.low,
            affectedAccountTitles: [a.title],
            summary: '${a.title} password is older than $staleDays days.',
          ),
        );
      }
    }

    return SecurityAuditReport(
      auditDate: now,
      totalAccountsAnalyzed: accounts.length,
      overallHealthScore: (100 - penalty).clamp(0, 100),
      findings: findings,
    );
  }
}
