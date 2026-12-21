// FILE: account_detail_screen.dart
// PURPOSE: Account details (#4), Live 2FA & Copy (#13-#14), Remove 2FA (#15-#16), Delete (#7).

import 'package:flutter/material.dart';

import '../model/account.dart';
import '../model/totp.dart';
import '../service/totp_service.dart';
import '../widgets/tudek_widgets.dart';
import 'setup_2fa_modal.dart';

class AccountDetailScreen extends StatefulWidget {
  final String accountId;
  final Listenable revision;
  final Account? Function(String id) getAccount;
  final int Function() getTotalAccountCount;
  final DateTime Function() nowProvider;
  final TotpService totpService;
  final String? initialBanner;
  final ValueChanged<String> onCopySensitive;
  final Future<bool> Function(Account account) onEditAccount;
  final Future<bool> Function(String accountId, TotpToken token)
  onAttachAuthenticator;
  final Future<bool> Function(String accountId) onRemoveAuthenticator;
  final Future<bool> Function(String accountId) onDeleteAccount;

  const AccountDetailScreen({
    super.key,
    required this.accountId,
    required this.revision,
    required this.getAccount,
    required this.getTotalAccountCount,
    required this.nowProvider,
    required this.totpService,
    this.initialBanner,
    required this.onCopySensitive,
    required this.onEditAccount,
    required this.onAttachAuthenticator,
    required this.onRemoveAuthenticator,
    required this.onDeleteAccount,
  });

  @override
  State<AccountDetailScreen> createState() => _AccountDetailScreenState();
}

class _AccountDetailScreenState extends State<AccountDetailScreen> {
  String? _banner;
  bool _showPassword = false;
  bool _usernameCopied = false;
  bool _passwordCopied = false;
  bool _codeCopied = false;
  int? _copiedCodeStep;

  @override
  void initState() {
    super.initState();
    _banner = widget.initialBanner;
  }

  String _formatOtp(String code) {
    if (code.length == 6) return '${code.substring(0, 3)} ${code.substring(3)}';
    if (code.length == 8) return '${code.substring(0, 4)} ${code.substring(4)}';
    return code;
  }

  Future<void> _handleSetup2FA(Account account) async {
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
      setState(() {
        _banner = 'Authenticator added to TuDek';
        _codeCopied = false;
      });
    }
  }

  Future<void> _handleRemoveAuthenticator(Account account) async {
    final confirmed = await showTuDekConfirmDialog(
      context: context,
      title: 'Remove authenticator?',
      affectedAccount: account.title,
      message: 'Removes 2FA code generation from TuDek only. This does not turn off 2FA on the website.',
      warningNote:
          'Make sure you have another way to sign in before removing this.',
      confirmLabel: 'Remove authenticator',
    );
    if (!confirmed || !mounted) return;
    final ok = await widget.onRemoveAuthenticator(account.id);
    if (ok && mounted) {
      setState(() {
        _banner = 'Authenticator removed from TuDek';
        _codeCopied = false;
        _copiedCodeStep = null;
      });
    }
  }

  Future<void> _handleDeleteAccount(Account account) async {
    final remaining = (widget.getTotalAccountCount() - 1).clamp(0, 999999);
    final remainingText = remaining == 0
        ? 'Your vault will be empty after deleting this.'
        : remaining == 1
        ? '1 account stays.'
        : '$remaining accounts stay.';
    final confirmed = await showTuDekConfirmDialog(
      context: context,
      title: 'Delete account?',
      affectedAccount: account.title,
      message:
          'Removes this login and authenticator from TuDek. Does not turn off 2FA on the website. $remainingText',
      warningNote:
          'Make sure you have another way to sign in before removing this.',
      confirmLabel: 'Delete account',
    );
    if (!confirmed || !mounted) return;
    final ok = await widget.onDeleteAccount(account.id);
    if (ok && mounted) {
      Navigator.of(context).pop('${account.title} deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.revision,
      builder: (context, _) {
        final account = widget.getAccount(widget.accountId);
        if (account == null) {
          return Scaffold(
            backgroundColor: V3Palette.bg,
            appBar: AppBar(
              backgroundColor: V3Palette.header,
              foregroundColor: V3Palette.ink,
              title: const Text('Account details'),
            ),
            body: const EmptyStateView(
              icon: Icons.info_outline,
              title: 'Account removed',
              subtitle: 'Return to your vault to view remaining accounts.',
            ),
          );
        }

        final token = account.totpToken;
        final now = widget.nowProvider();
        String? formattedCode;
        int remainingSecs = 30;
        int currentStep = 0;

        if (token != null) {
          final rawCode = widget.totpService.generateTotp(
            token,
            timestamp: now,
          );
          formattedCode = _formatOtp(rawCode);
          remainingSecs = widget.totpService.remainingSeconds(
            token.periodSeconds,
            timestamp: now,
          );
          currentStep =
              (now.millisecondsSinceEpoch ~/ 1000) ~/ token.periodSeconds;
        }

        final showCodeCopied = _codeCopied && _copiedCodeStep == currentStep;
        final isExpiringSoon = remainingSecs <= 5;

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
              'Account details',
              style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700),
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_banner != null) ...[
                    StatusBanner(
                      message: _banner!,
                      onDismiss: () => setState(() => _banner = null),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    account.title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: V3Palette.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _CredentialFieldBox(
                    label: 'Username',
                    value: account.usernameOrEmail,
                    trailing: AppButton(
                      key: const Key('detail_copy_username_button'),
                      label: _usernameCopied ? 'âœ“ Copied' : 'Copy username',
                      variant: AppButtonVariant.secondary,
                      height: 36,
                      fontSize: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      onPressed: () {
                        widget.onCopySensitive(account.usernameOrEmail);
                        setState(() {
                          _usernameCopied = true;
                          _passwordCopied = false;
                          _codeCopied = false;
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  _CredentialFieldBox(
                    label: 'Password',
                    value: _showPassword
                        ? account.password
                        : 'â€¢â€¢â€¢â€¢â€¢â€¢â€¢â€¢',
                    isMonospace: _showPassword,
                    trailing: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        AppButton(
                          key: const Key('detail_toggle_password_button'),
                          label: _showPassword ? 'Hide' : 'Show',
                          variant: AppButtonVariant.secondary,
                          height: 36,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                        ),
                        AppButton(
                          key: const Key('detail_copy_password_button'),
                          label: _passwordCopied
                              ? 'âœ“ Copied'
                              : 'Copy password',
                          variant: AppButtonVariant.secondary,
                          height: 36,
                          fontSize: 12,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          onPressed: () {
                            widget.onCopySensitive(account.password);
                            setState(() {
                              _passwordCopied = true;
                              _usernameCopied = false;
                              _codeCopied = false;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (token == null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: V3Palette.surface,
                        border: Border.all(color: V3Palette.border, width: 1.3),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Authenticator',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: V3Palette.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Not set up yet',
                            style: TextStyle(
                              fontSize: 13,
                              color: V3Palette.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppButton(
                            key: const Key('detail_setup_2fa_button'),
                            label: 'Set up 2FA',
                            variant: AppButtonVariant.primary,
                            fullWidth: true,
                            height: 44,
                            onPressed: () => _handleSetup2FA(account),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: V3Palette.surface,
                        border: Border.all(color: V3Palette.ink, width: 1.4),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Authenticator',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: V3Palette.inkSecondary,
                                  ),
                                ),
                              ),
                              if (showCodeCopied)
                                const StatusBadge(
                                  label: 'âœ“ Code copied',
                                  isWarning: false,
                                )
                              else
                                Text(
                                  'Refreshes in ${remainingSecs}s',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: V3Palette.inkMuted,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      formattedCode ?? '--- ---',
                                      key: const Key('detail_totp_code'),
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 30,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.2,
                                        color: V3Palette.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isExpiringSoon
                                          ? '! Expiring in ${remainingSecs}s'
                                          : 'Generates offline',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: isExpiringSoon
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                        color: isExpiringSoon
                                            ? V3Palette.ink
                                            : V3Palette.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              HealthRing(
                                progress: remainingSecs / token.periodSeconds,
                                size: 42,
                                strokeWidth: 3.4,
                                child: Text(
                                  '${remainingSecs}s',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: V3Palette.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          AppButton(
                            key: const Key('detail_copy_code_button'),
                            label: 'Copy code',
                            variant: AppButtonVariant.primary,
                            fullWidth: true,
                            height: 46,
                            onPressed: () {
                              final rawCode = widget.totpService.generateTotp(
                                token,
                                timestamp: now,
                              );
                              widget.onCopySensitive(rawCode);
                              setState(() {
                                _codeCopied = true;
                                _copiedCodeStep = currentStep;
                                _usernameCopied = false;
                                _passwordCopied = false;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  const Divider(color: V3Palette.borderLight, height: 1),
                  const SizedBox(height: 14),
                  const Text(
                    'MANAGE ACCOUNT',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: V3Palette.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    key: const Key('detail_edit_account_button'),
                    label: 'Edit account',
                    variant: AppButtonVariant.secondary,
                    fullWidth: true,
                    height: 44,
                    onPressed: () async {
                      final updated = await widget.onEditAccount(account);
                      if (updated && mounted) {
                        setState(() => _banner = 'Account updated');
                      }
                    },
                  ),
                  if (token != null) ...[
                    const SizedBox(height: 14),
                    AppButton(
                      key: const Key('detail_remove_2fa_button'),
                      label: 'Remove authenticator',
                      variant: AppButtonVariant.destructive,
                      fullWidth: true,
                      height: 44,
                      onPressed: () => _handleRemoveAuthenticator(account),
                    ),
                  ],
                  const SizedBox(height: 10),
                  AppButton(
                    key: const Key('detail_delete_account_button'),
                    label: 'Delete account',
                    variant: AppButtonVariant.destructive,
                    fullWidth: true,
                    height: 44,
                    onPressed: () => _handleDeleteAccount(account),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CredentialFieldBox extends StatelessWidget {
  final String label;
  final String value;
  final bool isMonospace;
  final Widget trailing;

  const _CredentialFieldBox({
    required this.label,
    required this.value,
    this.isMonospace = false,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: V3Palette.surface,
        border: Border.all(color: V3Palette.border, width: 1.2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: V3Palette.inkMuted),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    fontFamily: isMonospace ? 'monospace' : null,
                    color: V3Palette.ink,
                  ),
                ),
                trailing,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
