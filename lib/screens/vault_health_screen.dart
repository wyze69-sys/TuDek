// FILE: vault_health_screen.dart
// PURPOSE: Vault health audit screen (#18 Issues, #19 Refreshed, #20 No issues).

import 'package:flutter/material.dart';

import '../model/account.dart';
import '../model/audit.dart';
import '../model/totp.dart';
import '../service/security_service.dart';
import '../service/totp_service.dart';
import '../widgets/tudek_widgets.dart';
import 'account_form_screen.dart';
import 'setup_2fa_modal.dart';

class VaultHealthScreen extends StatefulWidget {
  final Listenable revision;
  final SecurityAuditReport Function() getAuditReport;
  final Account? Function(String title) getAccountByTitle;
  final SecurityService securityService;
  final TotpService totpService;
  final DateTime Function() nowProvider;
  final Future<bool> Function(Account account, {required bool isNew})
  onSaveAccount;
  final Future<bool> Function(String accountId, TotpToken token)
  onAttachAuthenticator;
  final ValueChanged<String> onCopySensitive;

  const VaultHealthScreen({
    super.key,
    required this.revision,
    required this.getAuditReport,
    required this.getAccountByTitle,
    required this.securityService,
    required this.totpService,
    required this.nowProvider,
    required this.onSaveAccount,
    required this.onAttachAuthenticator,
    required this.onCopySensitive,
  });

  @override
  State<VaultHealthScreen> createState() => _VaultHealthScreenState();
}

class _VaultHealthScreenState extends State<VaultHealthScreen> {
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

  String _titleForFinding(AuditFinding finding) {
    return switch (finding.type) {
      AuditFindingType.passwordReuse => '! Reused password',
      AuditFindingType.weakPassword => '! Weak password',
      AuditFindingType.missingTotp => '! Missing authenticator',
      AuditFindingType.stalePassword => '! Stale password (>180 days)',
    };
  }

  String _hintForFinding(AuditFinding finding) {
    return switch (finding.type) {
      AuditFindingType.missingTotp =>
        'Enable 2FA on website first, then add here.',
      AuditFindingType.passwordReuse ||
      AuditFindingType.weakPassword ||
      AuditFindingType.stalePassword =>
        'Change on website first, then save here.',
    };
  }

  String _actionLabelForFinding(AuditFinding finding) {
    return switch (finding.type) {
      AuditFindingType.missingTotp => 'Set up 2FA',
      AuditFindingType.passwordReuse ||
      AuditFindingType.weakPassword ||
      AuditFindingType.stalePassword => 'Update saved password',
    };
  }

  Future<void> _handleFixFinding(AuditFinding finding) async {
    final firstTitle = finding.affectedAccountTitles.first;
    final account = widget.getAccountByTitle(firstTitle);
    if (account == null || !mounted) return;

    if (finding.type == AuditFindingType.missingTotp) {
      final token = await Navigator.of(context).push<TotpToken>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => Setup2FAModal(
            accountTitle: account.title,
            accountUsername: account.usernameOrEmail,
            totpService: widget.totpService,
          ),
        ),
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
      setState(() => _banner = 'Password updated — ${updated.title}');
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

        final issueText = totalAccounts == 0
            ? 'Save an account to check offline'
            : findings.isEmpty
            ? '0 issues'
            : findings.length == 1
            ? '1 issue remaining'
            : '${findings.length} issues · checked offline';

        return Scaffold(
          backgroundColor: V3Palette.bg,
          appBar: AppBar(
            backgroundColor: V3Palette.header,
            foregroundColor: V3Palette.ink,
            elevation: 0,
            scrolledUnderElevation: 0,
            shape: const Border(
              bottom: BorderSide(color: V3Palette.border, width: 1.3),
            ),
            leading: IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.chevron_left, size: 28),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: const Text(
              'Vault health',
              style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                if (_banner != null) ...[
                  StatusBanner(
                    message: _banner!,
                    onDismiss: () => setState(() => _banner = null),
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: V3Palette.surface,
                    border: Border.all(color: V3Palette.border, width: 1.4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      HealthRing(
                        progress: score == null ? 0 : score / 100.0,
                        size: 46,
                        strokeWidth: 3.8,
                        child: Icon(
                          score == null ? Icons.block : Icons.shield_outlined,
                          size: 18,
                          color: V3Palette.ink,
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
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: V3Palette.ink,
                              ),
                            ),
                            Text(
                              issueText,
                              style: const TextStyle(
                                fontSize: 13,
                                color: V3Palette.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (totalAccounts == 0)
                  Column(
                    children: [
                      const EmptyStateView(
                        icon: Icons.block,
                        title: 'Not assessed',
                        subtitle: 'Save an account to check offline.',
                      ),
                      AppButton(
                        label: 'Back to vault',
                        variant: AppButtonVariant.primary,
                        height: 40,
                        fontSize: 13,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  )
                else if (findings.isEmpty)
                  Column(
                    children: [
                      EmptyStateView(
                        icon: Icons.check,
                        title: 'No issues detected',
                        subtitle: totalAccounts == 1
                            ? '1 account checked offline'
                            : '$totalAccounts accounts checked offline',
                      ),
                      AppButton(
                        label: 'Back to vault',
                        variant: AppButtonVariant.primary,
                        height: 40,
                        fontSize: 13,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  )
                else
                  for (final finding in findings) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: V3Palette.surface,
                        border: Border.all(color: V3Palette.border, width: 1.4),
                        borderRadius: BorderRadius.circular(4),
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
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: V3Palette.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(
                                label: '-${_penaltyForFinding(finding)} pts',
                                isWarning: true,
                                fontSize: 12,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            finding.affectedAccountTitles.join(', '),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: V3Palette.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _hintForFinding(finding),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: V3Palette.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppButton(
                            label: _actionLabelForFinding(finding),
                            variant: AppButtonVariant.primary,
                            height: 40,
                            fontSize: 13,
                            onPressed: () => _handleFixFinding(finding),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}
