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
  static const int weakScoreThreshold = 50;
  static const int reusedPasswordPenalty = 16;
  static const int weakPasswordPenalty = 15;
  static const int missingTotpPenalty = 8;
  static const int stalePasswordPenalty = 4;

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
    final pools = <String>[
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
      'abcdefghijklmnopqrstuvwxyz',
      '0123456789',
    ];
    if (includeSymbols) {
      pools.add('!@#\$%^&*()-_=+');
    }

    final chars = <String>[];
    for (final pool in pools) {
      chars.add(pool[rng.nextInt(pool.length)]);
    }

    final allChars = pools.join();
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

    if (password.length < 8) {
      score = score.clamp(0, 30);
    }
    if (_weakWords.any(lower.contains)) {
      score = (score - 30).clamp(0, 100);
    }

    score = score.clamp(0, 100);
    final PasswordStrengthLevel level;
    if (score < 40) {
      level = PasswordStrengthLevel.weak;
    } else if (score < 65) {
      level = PasswordStrengthLevel.fair;
    } else if (score < 85) {
      level = PasswordStrengthLevel.good;
    } else {
      level = PasswordStrengthLevel.strong;
    }

    return PasswordStrengthResult(score, level);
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

    final accountsByPassword = <String, List<Account>>{};
    for (final account in accounts) {
      accountsByPassword.putIfAbsent(account.password, () => []).add(account);
    }

    for (final group in accountsByPassword.values) {
      if (group.length < 2) continue;

      final titles = group.map((a) => a.title).toList();

      penalty += group.length * reusedPasswordPenalty;
      findings.add(
        AuditFinding(
          type: AuditFindingType.passwordReuse,
          severity: AuditSeverity.critical,
          affectedAccountTitles: titles,
          affectedAccountIds: group.map((a) => a.id).toList(),
          summary: '${group.length} accounts share the same password.',
        ),
      );
    }

    for (final account in accounts) {
      final strength = estimatePasswordStrength(account.password);
      if (strength.score < weakScoreThreshold) {
        penalty += weakPasswordPenalty;
        findings.add(
          AuditFinding(
            type: AuditFindingType.weakPassword,
            severity: AuditSeverity.high,
            affectedAccountTitles: [account.title],
            affectedAccountIds: [account.id],
            summary: '${account.title} has a weak password.',
          ),
        );
      }

      final passwordAge = now.difference(account.passwordUpdatedAt);
      if (passwordAge > const Duration(days: staleDays)) {
        penalty += stalePasswordPenalty;
        findings.add(
          AuditFinding(
            type: AuditFindingType.stalePassword,
            severity: AuditSeverity.low,
            affectedAccountTitles: [account.title],
            affectedAccountIds: [account.id],
            summary: '${account.title} password is older than $staleDays days.',
          ),
        );
      }
    }

    for (final account in vault.accountsWithout2FA) {
      penalty += missingTotpPenalty;
      findings.add(
        AuditFinding(
          type: AuditFindingType.missingTotp,
          severity: AuditSeverity.medium,
          affectedAccountTitles: [account.title],
          affectedAccountIds: [account.id],
          summary: '${account.title} does not have 2FA enabled.',
        ),
      );
    }

    return SecurityAuditReport(
      auditDate: now,
      totalAccountsAnalyzed: accounts.length,
      overallHealthScore: (100 - penalty).clamp(0, 100),
      findings: findings,
    );
  }
}
