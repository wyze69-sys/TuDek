import 'package:flutter/material.dart';

import '../model/account.dart';
import '../model/audit.dart';
import '../model/totp.dart';
import '../service/security_service.dart';
import '../service/totp_service.dart';
import '../widgets/widgets.dart';
import 'detail.dart';
import 'form.dart';

class HealthScreen extends StatefulWidget {
  final Listenable revision;
  final SecurityAuditReport Function() getAuditReport;
  final Account? Function(String id) getAccountById;
  final SecurityService securityService;
  final TotpService totpService;
  final DateTime Function() nowProvider;
  final Future<bool> Function(Account account, {required bool isNew})
  onSaveAccount;
  final Future<bool> Function(String accountId, TotpToken token)
  onAttachAuthenticator;
  final ValueChanged<String> onCopySensitive;

  const HealthScreen({
    super.key,
    required this.revision,
    required this.getAuditReport,
    required this.getAccountById,
    required this.securityService,
    required this.totpService,
    required this.nowProvider,
    required this.onSaveAccount,
    required this.onAttachAuthenticator,
    required this.onCopySensitive,
  });

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  String? _banner;

  int _penaltyForFinding(AuditFinding finding) {
    final count = finding.affectedAccountTitles.length;
    return switch (finding.type) {
      AuditFindingType.passwordReuse =>
        SecurityService.reusedPasswordPenalty * count,
      AuditFindingType.weakPassword =>
        SecurityService.weakPasswordPenalty * count,
      AuditFindingType.missingTotp =>
        SecurityService.missingTotpPenalty * count,
      AuditFindingType.stalePassword =>
        SecurityService.stalePasswordPenalty * count,
    };
  }

  String _titleForFinding(AuditFinding finding) => switch (finding.type) {
    AuditFindingType.passwordReuse => '! Reused password',
    AuditFindingType.weakPassword => '! Weak password',
    AuditFindingType.missingTotp => '! Missing authenticator',
    AuditFindingType.stalePassword => '! Stale password (>180 days)',
  };

  Future<void> _handleFixFinding(AuditFinding finding) async {
    if (finding.affectedAccountIds.isEmpty) return;
    final account = widget.getAccountById(finding.affectedAccountIds.first);
    if (account == null || !mounted) return;

    if (finding.type == AuditFindingType.missingTotp) {
      final token = await showSetup2FADialog(
        context: context,
        accountTitle: account.title,
        accountUsername: account.usernameOrEmail,
        totpService: widget.totpService,
      );
      if (token == null || !mounted) return;
      final ok = await widget.onAttachAuthenticator(account.id, token);
      if (ok && mounted) {
        setState(() => _banner = 'Authenticator added — ${account.title}');
      }
      return;
    }

    final updated = await Navigator.of(context).push<Account>(
      MaterialPageRoute(
        builder: (_) => AccountFormScreen(
          initialAccount: account,
          securityService: widget.securityService,
          nowProvider: widget.nowProvider,
          onSave: widget.onSaveAccount,
          onCopySensitive: widget.onCopySensitive,
        ),
      ),
    );
    if (updated != null && mounted) {
      final changedPassword = updated.password != account.password;
      setState(
        () => _banner = changedPassword
            ? 'Password updated — ${updated.title}'
            : 'Account updated — ${updated.title}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.revision,
      builder: (context, _) {
        final report = widget.getAuditReport();
        final score = report.overallHealthScore;
        final totalAccounts = report.totalAccountsAnalyzed;
        final findings = [...report.findings]
          ..sort(
            (a, b) => _penaltyForFinding(b).compareTo(_penaltyForFinding(a)),
          );

        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            title: const Text(
              'Vault health',
              style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_banner != null) ...[
                  StatusBanner(
                    message: _banner!,
                    onDismiss: () => setState(() => _banner = null),
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border.all(color: AppColors.ink, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: CircularProgressIndicator(
                          value: (score ?? 0) / 100.0,
                          strokeWidth: 4,
                          backgroundColor: AppColors.ringTrack,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              score == null ? 'Not assessed' : '$score/100',
                              key: const Key('vault_health_score'),
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              totalAccounts == 0
                                  ? 'Save an account to check offline'
                                  : '${report.ratingLabel} · ${findings.length} issue(s) · checked offline',
                              style: const TextStyle(color: AppColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (totalAccounts == 0)
                  const Center(child: Text('Not assessed'))
                else if (findings.isEmpty)
                  Column(
                    children: [
                      const SizedBox(height: 18),
                      const Text(
                        'No issues detected',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      AppButton(
                        label: 'Back to vault',
                        fullWidth: true,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'AUDIT FINDINGS (${findings.length})',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                  for (final finding in findings) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        border: Border.all(
                          color: AppColors.borderLight,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _titleForFinding(finding),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              StatusBadge(
                                label: '-${_penaltyForFinding(finding)} pts',
                                isWarning: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            finding.affectedAccountTitles.join(', '),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            finding.summary,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppButton(
                            label: finding.type == AuditFindingType.missingTotp
                                ? 'Set up 2FA'
                                : 'Update saved password',
                            fullWidth: true,
                            onPressed: () => _handleFixFinding(finding),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
