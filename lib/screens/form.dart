import 'package:flutter/material.dart';

import '../model/account.dart';
import '../service/security_service.dart';
import '../widgets/widgets.dart';

class AccountFormScreen extends StatefulWidget {
  final Account? initialAccount;
  final SecurityService securityService;
  final DateTime Function() nowProvider;
  final Future<bool> Function(Account account, {required bool isNew}) onSave;
  final ValueChanged<String> onCopySensitive;

  const AccountFormScreen({
    super.key,
    this.initialAccount,
    required this.securityService,
    required this.nowProvider,
    required this.onSave,
    required this.onCopySensitive,
  });

  bool get isEditing => initialAccount != null;

  @override
  State<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<AccountFormScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;

  bool _obscurePassword = true;
  bool _copiedFeedback = false;
  bool _isSaving = false;

  String? _titleError;
  String? _usernameError;
  String? _passwordError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAccount;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _usernameController = TextEditingController(
      text: initial?.usernameOrEmail ?? '',
    );
    _passwordController = TextEditingController(text: initial?.password ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _strengthLabel(PasswordStrengthLevel level) {
    return switch (level) {
      PasswordStrengthLevel.weak => 'Weak',
      PasswordStrengthLevel.fair => 'Fair',
      PasswordStrengthLevel.good => 'Good',
      PasswordStrengthLevel.strong => 'Strong',
    };
  }

  void _handleGeneratePassword() {
    final generated = widget.securityService.generatePassword(length: 16);
    setState(() {
      _passwordController.text = generated;
      _obscurePassword = false;
      _copiedFeedback = false;
      _passwordError = null;
    });
  }

  Future<void> _handleSubmit() async {
    if (_isSaving) return;
    final title = _titleController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    final nextTitleErr = title.isEmpty ? 'Enter an account name' : null;
    final nextUserErr = username.isEmpty ? 'Enter a username or email' : null;
    final nextPwErr = password.isEmpty ? 'Enter a password' : null;

    if (nextTitleErr != null || nextUserErr != null || nextPwErr != null) {
      setState(() {
        _titleError = nextTitleErr;
        _usernameError = nextUserErr;
        _passwordError = nextPwErr;
      });
      return;
    }

    final now = widget.nowProvider();
    final initial = widget.initialAccount;
    final account = Account(
      id: initial?.id ?? 'acc_${now.microsecondsSinceEpoch}',
      title: title,
      usernameOrEmail: username,
      password: password,
      totpToken: initial?.totpToken,
      passwordUpdatedAt: initial == null || password != initial.password
          ? now
          : initial.passwordUpdatedAt,
    );

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    final saved = await widget.onSave(account, isNew: initial == null);
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (!saved) {
        _saveError = 'Could not save account. Please try again.';
      }
    });
    if (saved) {
      Navigator.of(context).pop(account);
    }
  }

  @override
  Widget build(BuildContext context) {
    final password = _passwordController.text;
    final strength = password.isEmpty
        ? null
        : widget.securityService.estimatePasswordStrength(password);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Edit account' : 'Add account',
          style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Account name *',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('form_account_name_field'),
                controller: _titleController,
                decoration: InputDecoration(
                  errorText: _titleError,
                ),
                onChanged: (_) {
                  if (_titleError != null) setState(() => _titleError = null);
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Username or email *',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('form_username_field'),
                controller: _usernameController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  errorText: _usernameError,
                ),
                onChanged: (_) {
                  if (_usernameError != null) {
                    setState(() => _usernameError = null);
                  }
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Password *',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('form_password_field'),
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        errorText: _passwordError,
                        suffixIcon: TextButton(
                          key: const Key('form_password_toggle_button'),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          child: Text(_obscurePassword ? 'Show' : 'Hide'),
                        ),
                      ),
                      onChanged: (_) => setState(() {
                        _passwordError = null;
                        _copiedFeedback = false;
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppButton(
                    key: const Key('form_generate_button'),
                    label: 'Generate',
                    isPrimary: false,
                    height: 54,
                    onPressed: _handleGeneratePassword,
                  ),
                ],
              ),
              if (strength != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Password strength: ${_strengthLabel(strength.level)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    AppButton(
                      key: const Key('form_copy_password_button'),
                      label: _copiedFeedback ? '✓ Copied' : 'Copy password',
                      isPrimary: false,
                      height: 40,
                      onPressed: () {
                        widget.onCopySensitive(_passwordController.text);
                        setState(() => _copiedFeedback = true);
                      },
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Text(
                widget.isEditing
                    ? 'Change on the website first, then save changes here.'
                    : 'You can set up 2FA after saving.',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 20),
              if (_saveError != null) ...[
                Text(
                  _saveError!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dotAlert,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              AppButton(
                key: const Key('form_save_button'),
                label: widget.isEditing ? 'Save changes' : 'Save account',
                fullWidth: true,
                height: 48,
                onPressed: _isSaving ? null : _handleSubmit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
