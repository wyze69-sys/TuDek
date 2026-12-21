// FILE: account_form_screen.dart
// PURPOSE: Add / Edit account screen (#2 Blank, #3 Error recovery, #19->#20 Edit inset).

import 'package:flutter/material.dart';

import '../model/account.dart';
import '../service/security_service.dart';
import '../widgets/tudek_widgets.dart';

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

  late final String _initialTitle;
  late final String _initialUsername;
  late final String _initialPassword;

  bool _obscurePassword = true;
  bool _justGenerated = false;
  bool _copiedFeedback = false;
  bool _isSaving = false;
  bool _allowPop = false;

  String? _titleError;
  String? _usernameError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAccount;
    _initialTitle = initial?.title ?? '';
    _initialUsername = initial?.usernameOrEmail ?? '';
    _initialPassword = initial?.password ?? '';

    _titleController = TextEditingController(text: _initialTitle);
    _usernameController = TextEditingController(text: _initialUsername);
    _passwordController = TextEditingController(text: _initialPassword);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _titleController.text != _initialTitle ||
      _usernameController.text != _initialUsername ||
      _passwordController.text != _initialPassword;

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
      _justGenerated = true;
      _copiedFeedback = false;
      _passwordError = null;
    });
  }

  void _handleCopyPassword() {
    final value = _passwordController.text;
    if (value.isEmpty) return;
    widget.onCopySensitive(value);
    setState(() => _copiedFeedback = true);
  }

  Future<void> _handleBackRequest() async {
    if (_isSaving) return;
    if (!_isDirty) {
      setState(() => _allowPop = true);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final discard = await showTuDekConfirmDialog(
      context: context,
      title: 'Discard unsaved changes?',
      message: 'Any edits you made on this form will be lost.',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
    );
    if (discard && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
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

    setState(() => _isSaving = true);
    final saved = await widget.onSave(account, isNew: initial == null);
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (saved) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop(account);
    }
  }

  @override
  Widget build(BuildContext context) {
    final password = _passwordController.text;
    final showStrength = password.isNotEmpty;
    final strength = showStrength
        ? widget.securityService.estimatePasswordStrength(password)
        : null;

    return PopScope(
      canPop: _allowPop || !_isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackRequest();
        }
      },
      child: Scaffold(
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
            onPressed: _handleBackRequest,
          ),
          title: Text(
            widget.isEditing ? 'Edit account' : 'Add account',
            style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '* Required',
                    style: TextStyle(fontSize: 12, color: V3Palette.inkMuted),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Account name *',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: V3Palette.ink,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('form_account_name_field'),
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  decoration: _inputDecoration(hasError: _titleError != null),
                  onChanged: (_) {
                    if (_titleError != null) {
                      setState(() => _titleError = null);
                    }
                  },
                ),
                if (_titleError != null)
                  InlineFieldError(message: _titleError!),
                const SizedBox(height: 16),
                const Text(
                  'Username or email *',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: V3Palette.ink,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  key: const Key('form_username_field'),
                  controller: _usernameController,
                  textInputAction: TextInputAction.next,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _inputDecoration(
                    hasError: _usernameError != null,
                  ),
                  onChanged: (_) {
                    if (_usernameError != null) {
                      setState(() => _usernameError = null);
                    }
                  },
                ),
                if (_usernameError != null)
                  InlineFieldError(message: _usernameError!),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Password *',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: V3Palette.ink,
                        ),
                      ),
                    ),
                    if (_justGenerated)
                      const StatusBadge(
                        label: 'âœ“ Generated',
                        isWarning: false,
                        fontSize: 10.5,
                      ),
                  ],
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
                        enableSuggestions: false,
                        autocorrect: false,
                        style: const TextStyle(fontFamily: 'monospace'),
                        decoration: _inputDecoration(
                          hasError: _passwordError != null,
                          suffix: Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: AppButton(
                              key: const Key('form_password_toggle_button'),
                              label: _obscurePassword ? 'Show' : 'Hide',
                              variant: AppButtonVariant.secondary,
                              height: 32,
                              fontSize: 11.5,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              onPressed: () {
                                setState(
                                  () => _obscurePassword = !_obscurePassword,
                                );
                              },
                            ),
                          ),
                        ),
                        onChanged: (_) {
                          setState(() {
                            _passwordError = null;
                            _justGenerated = false;
                            _copiedFeedback = false;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      key: const Key('form_generate_button'),
                      label: 'Generate',
                      variant: AppButtonVariant.secondary,
                      height: 48,
                      fontSize: 13,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      onPressed: _handleGeneratePassword,
                    ),
                  ],
                ),
                if (_passwordError != null)
                  InlineFieldError(message: _passwordError!),
                if (showStrength && strength != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Password strength: ${_strengthLabel(strength.level)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: V3Palette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      AppButton(
                        key: const Key('form_copy_password_button'),
                        label: _copiedFeedback ? 'âœ“ Copied' : 'Copy password',
                        variant: AppButtonVariant.secondary,
                        height: 34,
                        fontSize: 12,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        onPressed: _handleCopyPassword,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                if (widget.isEditing) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: V3Palette.surfaceTint,
                      border: Border.all(
                        color: V3Palette.borderLight,
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '1. Copy & change on website first',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: V3Palette.ink,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          '2. Then save changes in TuDek',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: V3Palette.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const Text(
                    'You can set up 2FA after saving.',
                    style: TextStyle(fontSize: 12.5, color: V3Palette.inkMuted),
                  ),
                ],
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('form_save_button'),
                  label: widget.isEditing ? 'Save changes' : 'Save account',
                  variant: _isSaving
                      ? AppButtonVariant.disabled
                      : AppButtonVariant.primary,
                  fullWidth: true,
                  height: 48,
                  onPressed: _isSaving ? null : _handleSubmit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({required bool hasError, Widget? suffix}) {
    final borderColor = hasError ? V3Palette.ink : V3Palette.border;
    final width = hasError ? 1.8 : 1.2;
    return InputDecoration(
      filled: true,
      fillColor: V3Palette.surface,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      suffixIcon: suffix == null
          ? null
          : Row(mainAxisSize: MainAxisSize.min, children: [suffix]),
      suffixIconConstraints: const BoxConstraints(minHeight: 32, minWidth: 0),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(3),
        borderSide: BorderSide(color: borderColor, width: width),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(3),
        borderSide: const BorderSide(color: V3Palette.ink, width: 1.8),
      ),
    );
  }
}
