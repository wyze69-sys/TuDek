enum AuditFindingType { passwordReuse, weakPassword, missingTotp, stalePassword }

enum AuditSeverity { critical, high, medium, low } //reuse , weak , no 2fa ,old password

class AuditFinding {
  final AuditFindingType type;
  final AuditSeverity severity;
  final List<String> affectedAccountTitles;
  final List<String> affectedAccountIds;
  final String summary;

  AuditFinding({
    required this.type,
    required this.severity,
    required List<String> affectedAccountTitles,
    List<String> affectedAccountIds = const [],
    required this.summary,
  }) : affectedAccountTitles = List.unmodifiable(affectedAccountTitles),
       affectedAccountIds = List.unmodifiable(affectedAccountIds) {
    if (this.affectedAccountTitles.isEmpty || summary.trim().isEmpty) {
      throw ArgumentError(
        'Audit finding needs at least one account and a summary.',
      );
    }
  }
}

class SecurityAuditReport {
  final DateTime auditDate;
  final int totalAccountsAnalyzed;
  final int? overallHealthScore;
  final List<AuditFinding> findings;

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

  String get ratingLabel {
    final score = overallHealthScore;
    if (score == null) return 'Not Assessed';
    if (score >= 90) return 'Fortress Grade';
    if (score >= 75) return 'Good Standing';
    if (score >= 50) return 'Needs Attention';
    return 'At Risk';
  }
}
