import 'package:flutter/material.dart';

import '../model/account.dart';
import '../model/totp.dart';
import '../service/totp_service.dart';
import '../widgets/widgets.dart';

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
  String? _copiedField;
  String? _copiedCode;

  void _copy(String field, String value, {String? code}) {
    widget.onCopySensitive(value);
    setState(() {
      _copiedField = field;
      _copiedCode = field == 'code' ? code : null;
    });
  }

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
    final token = await showSetup2FADialog(
      context: context,
      accountTitle: account.title,
      accountUsername: account.usernameOrEmail,
      totpService: widget.totpService,
    );
    if (token == null || !mounted) return;
    final ok = await widget.onAttachAuthenticator(account.id, token);
    if (ok && mounted) {
      setState(() {
        _banner = 'Authenticator added to TuDek';
        _copiedField = null;
        _copiedCode = null;
      });
    }
  }

  Future<void> _handleRemoveAuthenticator(Account account) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Remove authenticator?',
      accountName: account.title,
      message: 'Removes 2FA code generation from TuDek only. This does not turn off 2FA on the website.\n\nMake sure you have another way to sign in before removing this.',
      confirmLabel: 'Remove authenticator',
    );
    if (!confirmed || !mounted) return;
    final ok = await widget.onRemoveAuthenticator(account.id);
    if (ok && mounted) {
      setState(() {
        _banner = 'Authenticator removed from TuDek';
        _copiedField = null;
        _copiedCode = null;
      });
    }
  }

  Future<void> _handleDeleteAccount(Account account) async {
    final remaining = (widget.getTotalAccountCount() - 1).clamp(0, 999999);
    final remainingText = remaining == 0
        ? 'Your vault will be empty after deleting this.'
        : '$remaining account(s) stay.';
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'Delete account?',
      accountName: account.title,
      message:
          'Removes this login and authenticator from TuDek. Does not turn off 2FA on the website. $remainingText\n\nMake sure you have another way to sign in before removing this.',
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
            appBar: AppBar(title: const Text('Account details')),
            body: const Center(child: Text('Account removed')),
          );
        }

        final token = account.totpToken;
        final now = widget.nowProvider();
        final String? code = token == null
            ? null
            : _formatOtp(
                widget.totpService.generateTotp(token, timestamp: now),
              );
        final int remainingSecs = token == null
            ? 30
            : widget.totpService.remainingSeconds(
                token.periodSeconds,
                timestamp: now,
              );

        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            title: const Text(
              'Account details',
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
                Text(
                  account.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _buildFieldCard(
                  label: 'Username',
                  value: account.usernameOrEmail,
                  actions: AppButton(
                    key: const Key('detail_copy_username_button'),
                    label: _copiedField == 'username'
                        ? '✓ Copied'
                        : 'Copy username',
                    isPrimary: false,
                    height: 40,
                    onPressed: () => _copy('username', account.usernameOrEmail),
                  ),
                ),
                const SizedBox(height: 10),
                _buildFieldCard(
                  label: 'Password',
                  value: _showPassword ? account.password : '••••••••',
                  actions: Wrap(
                    spacing: 6,
                    children: [
                      AppButton(
                        key: const Key('detail_toggle_password_button'),
                        label: _showPassword ? 'Hide' : 'Show',
                        isPrimary: false,
                        height: 40,
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                      ),
                      AppButton(
                        key: const Key('detail_copy_password_button'),
                        label: _copiedField == 'password'
                            ? '✓ Copied'
                            : 'Copy password',
                        isPrimary: false,
                        height: 40,
                        onPressed: () => _copy('password', account.password),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border.all(color: AppColors.ink, width: 1.5),
                  ),
                  child: token == null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Authenticator',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Not set up yet',
                              style: TextStyle(color: AppColors.inkMuted),
                            ),
                            const SizedBox(height: 12),
                            AppButton(
                              key: const Key('detail_setup_2fa_button'),
                              label: 'Set up 2FA',
                              fullWidth: true,
                              onPressed: () => _handleSetup2FA(account),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Authenticator',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.inkSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _copiedField == 'code' && _copiedCode == code
                                        ? '✓ Code copied'
                                        : 'Refreshes in ${remainingSecs}s',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        code ?? '--- ---',
                                        key: const Key('detail_totp_code'),
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 28,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        remainingSecs <= 5
                                            ? '! Expiring in ${remainingSecs}s'
                                            : 'Generates offline',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 42,
                                  height: 42,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      CircularProgressIndicator(
                                        value:
                                            remainingSecs / token.periodSeconds,
                                        strokeWidth: 3.4,
                                        backgroundColor: AppColors.ringTrack,
                                        color: AppColors.ink,
                                      ),
                                      Text(
                                        '${remainingSecs}s',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            AppButton(
                              key: const Key('detail_copy_code_button'),
                              label: 'Copy code',
                              fullWidth: true,
                              onPressed: () => _copy(
                                'code',
                                widget.totpService.generateTotp(
                                  token,
                                  timestamp: now,
                                ),
                                code: code,
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 12),
                AppButton(
                  key: const Key('detail_edit_account_button'),
                  label: 'Edit account',
                  isPrimary: false,
                  fullWidth: true,
                  onPressed: () async {
                    final updated = await widget.onEditAccount(account);
                    if (updated && mounted) {
                      setState(() => _banner = 'Account updated');
                    }
                  },
                ),
                if (token != null) ...[
                  const SizedBox(height: 10),
                  AppButton(
                    key: const Key('detail_remove_2fa_button'),
                    label: 'Remove authenticator',
                    isPrimary: false,
                    isDestructive: true,
                    fullWidth: true,
                    onPressed: () => _handleRemoveAuthenticator(account),
                  ),
                ],
                const SizedBox(height: 10),
                AppButton(
                  key: const Key('detail_delete_account_button'),
                  label: 'Delete account',
                  isPrimary: false,
                  isDestructive: true,
                  fullWidth: true,
                  onPressed: () => _handleDeleteAccount(account),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFieldCard({
    required String label,
    required String value,
    required Widget actions,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.borderLight, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerRight, child: actions),
        ],
      ),
    );
  }
}

Future<TotpToken?> showSetup2FADialog({
  required BuildContext context,
  required String accountTitle,
  required String accountUsername,
  required TotpService totpService,
}) {
  return showDialog<TotpToken>(
    context: context,
    builder: (dialogContext) => _Setup2FADialog(
      accountTitle: accountTitle,
      accountUsername: accountUsername,
      totpService: totpService,
    ),
  );
}

class _Setup2FADialog extends StatefulWidget {
  final String accountTitle;
  final String accountUsername;
  final TotpService totpService;

  const _Setup2FADialog({
    required this.accountTitle,
    required this.accountUsername,
    required this.totpService,
  });

  @override
  State<_Setup2FADialog> createState() => _Setup2FADialogState();
}

class _Setup2FADialogState extends State<_Setup2FADialog> {
  final TextEditingController _keyController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  void _addManualKey() {
    try {
      final clean = normalizeTotpSecretBase32(_keyController.text);
      Navigator.of(context).pop(
        TotpToken(
          issuer: widget.accountTitle,
          accountName: widget.accountUsername,
          secretKeyBase32: clean,
        ),
      );
    } on FormatException {
      setState(() {
        _error = 'Invalid setup key. Use A-Z and 2-7 only.';
      });
    }
  }

  void _useSampleQr() {
    final uri =
        'otpauth://totp/${Uri.encodeComponent(widget.accountTitle)}:${Uri.encodeComponent(widget.accountUsername)}'
        '?secret=JBSWY3DPEHPK3PXP&issuer=${Uri.encodeComponent(widget.accountTitle)}';
    final token = widget.totpService.parseOtpAuthUri(uri);
    Navigator.of(context).pop(token);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: AppColors.ink, width: 1.5),
      ),
      title: Text(
        'Set up 2FA — ${widget.accountTitle}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter the setup key from your website\'s 2FA settings, or test with a demo setup key.',
              style: TextStyle(fontSize: 12.5, color: AppColors.inkSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('setup_key_field'),
              controller: _keyController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Setup key (Base32)',
                hintText: 'JBSW Y3DP EHPK 3PXP',
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 10),
            AppButton(
              key: const Key('setup_2fa_sample_qr_button'),
              label: 'Use demo setup key',
              isPrimary: false,
              fullWidth: true,
              height: 44,
              onPressed: _useSampleQr,
            ),
          ],
        ),
      ),
      actions: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(
              key: const Key('setup_2fa_add_manual_button'),
              label: 'Add authenticator',
              isPrimary: true,
              fullWidth: true,
              onPressed: _addManualKey,
            ),
            const SizedBox(height: 8),
            AppButton(
              label: 'Cancel',
              isPrimary: false,
              fullWidth: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }
}
