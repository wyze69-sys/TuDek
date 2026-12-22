// FILE: audit.dart
// PURPOSE: Defines the output structures of SecurityService.auditVault():
//   individual security warnings (AuditFinding) and the full vault summary (SecurityAuditReport).
// OOP ROLE / RELATIONSHIP: Composition (SecurityAuditReport ◆─ AuditFinding).
//   Findings only exist inside a specific SecurityAuditReport snapshot.
// HOW TO EXPLAIN: "SecurityAuditReport holds the vault health score and a list
//   of AuditFinding warnings. An empty vault must have a null score ('Not Assessed')
//   instead of falsely showing 100/100."

// PART 1: Categories and severity levels for the 4 audit rules
enum AuditFindingType {
  passwordReuse, // Same password used across 2 or more accounts (most dangerous)
  weakPassword, // Password strength score < 50
  missingTotp, // Account has no 2FA (totpToken == null)
  stalePassword, // Password has not been updated in > 180 days
}

enum AuditSeverity { critical, high, medium, low }

// PART 2: One security issue detected during a vault audit
class AuditFinding {
  final AuditFindingType type; // Which rule failed
  final AuditSeverity severity; // How urgent it is (critical -> low)
  final List<String>
  affectedAccountTitles; // Read-only list of affected account names
  final String summary; // Human-readable message shown on SecurityHealthScreen

  // WHY List.unmodifiable: creates a defensive read-only copy so outside callers
  // cannot add/remove items from affectedAccountTitles after creation.
  AuditFinding({
    required this.type,
    required this.severity,
    required List<String> affectedAccountTitles,
    required this.summary,
  }) : affectedAccountTitles = List.unmodifiable(affectedAccountTitles) {
    // Every warning must point to at least 1 account and have a non-blank description.
    if (this.affectedAccountTitles.isEmpty || summary.trim().isEmpty) {
      throw ArgumentError(
        'Audit finding needs at least one account and a summary.',
      );
    }
  }
}

// PART 3: Full vault health report produced by SecurityService.auditVault()
class SecurityAuditReport {
  final DateTime auditDate; // When the audit ran
  final int totalAccountsAnalyzed; // Number of accounts in the Vault
  final int?
  overallHealthScore; // Nullable int?: null when empty, 0-100 when assessed
  final List<AuditFinding> findings; // Read-only list of detected warnings

  // Constructor enforces a key domain invariant:
  // - Empty vault (0 accounts) MUST have overallHealthScore == null ("Not Assessed"),
  //   because giving 0 accounts a score like 100/100 would mislead the user.
  // - Non-empty vault (1+ accounts) MUST have a numeric score (0-100).
  SecurityAuditReport({
    required this.auditDate,
    required this.totalAccountsAnalyzed,
    required this.overallHealthScore,
    required List<AuditFinding> findings,
  }) : findings = List.unmodifiable(findings) {
    final isEmpty = totalAccountsAnalyzed == 0;
    if (isEmpty && overallHealthScore != null) {
      throw ArgumentError('An empty vault must have a null health score.');
    }
    if (!isEmpty && overallHealthScore == null) {
      throw ArgumentError('A non-empty vault must have a health score.');
    }
  }

  // PART 4: Translates the numeric health score into a status label for the UI
  String get ratingLabel {
    final score = overallHealthScore;
    if (score == null) return 'Not Assessed'; // 0 accounts in vault
    if (score >= 90) return 'Fortress Grade'; // 90-100
    if (score >= 75) return 'Good Standing'; // 75-89
    if (score >= 50) return 'Needs Attention'; // 50-74
    return 'At Risk'; // 0-49
  }
}
