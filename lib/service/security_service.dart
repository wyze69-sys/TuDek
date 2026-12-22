// FILE: security_service.dart
// PURPOSE: Contains all password-security and vault-auditing business logic.
// OOP ROLE / RELATIONSHIP: Service Layer (stateless helper class) that operates
//   across Vault, Account, SecurityAuditReport, and AuditFinding without UI code.
// HOW TO EXPLAIN: "SecurityService has 3 public operations: (1) generatePassword
//   creates a cryptographically random password, (2) estimatePasswordStrength
//   scores a password from 0 to 100, and (3) auditVault runs 4 security rules
//   across all accounts in the Vault to produce a SecurityAuditReport."
import 'dart:math';

import '../model/account.dart';
import '../model/audit.dart';
import '../model/vault.dart';

// PART 1: Password strength levels and return object
enum PasswordStrengthLevel { weak, fair, good, strong }

// Bundles numeric score (0-100) together with its human-readable level.
class PasswordStrengthResult {
  final int score;
  final PasswordStrengthLevel level;

  const PasswordStrengthResult(this.score, this.level);
}

class SecurityService {
  // PART 2: Named rule constants & weak-word dictionary
  // WHY named constants instead of "magic numbers": makes grading thresholds
  // and score deductions easy to read, explain, and tune in one place.
  static const int staleDays =
      180; // Passwords strictly older than 180 days are flagged stale
  static const int weakScoreThreshold =
      50; // Passwords scoring below 50 are flagged weak
  static const int reusedPasswordPenalty =
      16; // -16 pts per account sharing a duplicate password
  static const int weakPasswordPenalty =
      15; // -15 pts per account with a weak password
  static const int missingTotpPenalty = 8; // -8 pts per account missing 2FA
  static const int stalePasswordPenalty =
      4; // -4 pts per stale password (> 180 days)

  // Common passwords and CADT/student context words that weaken a password.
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

  // PART 3 (Operation 1): Generates a random password of length 8..64
  // Optional `random` lets unit tests inject a seeded Random(42) for repeatable
  // tests, while real app calls leave it null to use OS-level Random.secure().
  String generatePassword({
    int length = 16,
    bool includeSymbols = true,
    Random? random,
  }) {
    // Step 1: Reject lengths shorter than 8 or longer than 64 characters.
    if (length < 8 || length > 64) {
      throw ArgumentError('Password length must be between 8 and 64.');
    }

    // Step 2: Select cryptographic RNG by default, and prepare character pools
    // (uppercase, lowercase, digits, plus symbols if enabled).
    final rng = random ?? Random.secure();
    final pools = <String>[
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
      'abcdefghijklmnopqrstuvwxyz',
      '0123456789',
    ];
    if (includeSymbols) {
      pools.add('!@#\$%^&*()-_=+');
    }

    // Step 3: Guarantee character variety by taking 1 random char from EACH pool first.
    final chars = <String>[];
    for (final pool in pools) {
      chars.add(pool[rng.nextInt(pool.length)]);
    }

    // Step 4: Fill remaining length from all pools combined, then shuffle so the
    // first 3-4 positions do not follow a predictable Upper-Lower-Digit-Symbol order.
    final allChars = pools.join();
    while (chars.length < length) {
      chars.add(allChars[rng.nextInt(allChars.length)]);
    }

    chars.shuffle(rng);
    return chars.join();
  }

  // PART 4 (Operation 2): Scores password strength (0-100) and maps to a level
  PasswordStrengthResult estimatePasswordStrength(String password) {
    // Step 1: Early returns for empty input (0) or exact weak-word match (10).
    if (password.isEmpty) {
      return const PasswordStrengthResult(0, PasswordStrengthLevel.weak);
    }

    final lower = password.toLowerCase();
    if (_weakWords.contains(lower)) {
      return const PasswordStrengthResult(10, PasswordStrengthLevel.weak);
    }

    // Step 2: Base length points + character-variety bonuses:
    // - Length gives 4 points per character, capped at 50 (reaches max 50 at 13+ chars)
    // - Lowercase [a-z] adds +10, Uppercase [A-Z] adds +15, Digit [0-9] adds +10,
    //   Symbol [^a-zA-Z0-9] adds +15 (max variety bonus = 50 -> 50 + 50 = 100 max)
    int score = (password.length * 4).clamp(0, 50);
    if (RegExp(r'[a-z]').hasMatch(password)) score += 10;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 15;
    if (RegExp(r'[0-9]').hasMatch(password)) score += 10;
    if (RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) score += 15;

    // Step 3: Penalties for risky patterns:
    // - Short passwords (< 8 chars) can never score above 30, even with symbols
    // - Passwords containing a weak word as a substring (e.g. "cadt2026!") lose 30 pts
    if (password.length < 8) {
      score = score.clamp(0, 30);
    }
    if (_weakWords.any(lower.contains)) {
      score = (score - 30).clamp(0, 100);
    }

    // Step 4: Clamp final score to 0..100 and map to Weak / Fair / Good / Strong.
    score = score.clamp(0, 100);
    final PasswordStrengthLevel level;
    if (score < 40) {
      level = PasswordStrengthLevel.weak; // 0-39
    } else if (score < 65) {
      level = PasswordStrengthLevel.fair; // 40-64
    } else if (score < 85) {
      level = PasswordStrengthLevel.good; // 65-84
    } else {
      level = PasswordStrengthLevel.strong; // 85-100
    }

    return PasswordStrengthResult(score, level);
  }

  // PART 5 (Operation 3): Multi-entity audit across all accounts in a Vault
  // Starts at 100 points and subtracts penalties for each rule broken.
  SecurityAuditReport auditVault(Vault vault, {required DateTime now}) {
    final accounts = vault.accounts;
    // Step 1: Empty vault guard — cannot be assessed yet, so score must be null ("Not Assessed").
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

    // Step 2 (Rule 1 - Password Reuse, Critical, -16 pts per sharing account):
    // Group accounts in a Map keyed by their password string using putIfAbsent.
    // Any group with 2 or more accounts means those accounts share the same password.
    final accountsByPassword = <String, List<Account>>{};
    for (final account in accounts) {
      accountsByPassword.putIfAbsent(account.password, () => []).add(account);
    }

    for (final group in accountsByPassword.values) {
      if (group.length < 2) continue;

      final titles = <String>[];
      for (final account in group) {
        titles.add(account.title);
      }

      penalty += group.length * reusedPasswordPenalty;
      findings.add(
        AuditFinding(
          type: AuditFindingType.passwordReuse,
          severity: AuditSeverity.critical,
          affectedAccountTitles: titles,
          summary: '${group.length} accounts share the same password.',
        ),
      );
    }

    // Step 3 (Rules 2, 3, 4 - Per-Account Loop):
    for (final account in accounts) {
      // Rule 2 (Weak Password, High, -15 pts): reuse Operation 2 to check strength < 50.
      final strength = estimatePasswordStrength(account.password);
      if (strength.score < weakScoreThreshold) {
        penalty += weakPasswordPenalty;
        findings.add(
          AuditFinding(
            type: AuditFindingType.weakPassword,
            severity: AuditSeverity.high,
            affectedAccountTitles: [account.title],
            summary: '${account.title} has a weak password.',
          ),
        );
      }

      // Rule 3 (Missing 2FA, Medium, -8 pts): check Account.has2FA.
      // EXAMPLE: 1 strong account without 2FA -> 100 - 8 = 92/100 (matches Wireframe 4 & 12).
      if (!account.has2FA) {
        penalty += missingTotpPenalty;
        findings.add(
          AuditFinding(
            type: AuditFindingType.missingTotp,
            severity: AuditSeverity.medium,
            affectedAccountTitles: [account.title],
            summary: '${account.title} does not have 2FA enabled.',
          ),
        );
      }

      // Rule 4 (Stale Password, Low, -4 pts): strictly > 180 days since last update.
      // Boundary note: exactly 180 days is still OK; 181 days triggers this finding.
      final passwordAge = now.difference(account.passwordUpdatedAt);
      if (passwordAge > const Duration(days: staleDays)) {
        penalty += stalePasswordPenalty;
        findings.add(
          AuditFinding(
            type: AuditFindingType.stalePassword,
            severity: AuditSeverity.low,
            affectedAccountTitles: [account.title],
            summary: '${account.title} password is older than $staleDays days.',
          ),
        );
      }
    }

    // Step 4: Subtract accumulated penalties from 100, clamp to 0..100 so score
    // can never go negative, and return the final SecurityAuditReport.
    return SecurityAuditReport(
      auditDate: now,
      totalAccountsAnalyzed: accounts.length,
      overallHealthScore: (100 - penalty).clamp(0, 100),
      findings: findings,
    );
  }
}
