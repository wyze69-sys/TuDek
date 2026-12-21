// FILE: setup_2fa_modal.dart
// PURPOSE: Set up 2FA modal (#9 Scan QR, #10 Verify, #11 Camera denied, #12 Manual key).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/totp.dart';
import '../service/totp_service.dart';
import '../widgets/tudek_widgets.dart';

enum _SetupMode { qrScan, qrVerify, cameraDenied, manualKey }

class Setup2FAModal extends StatefulWidget {
  final String accountTitle;
  final String accountUsername;
  final TotpService totpService;

  const Setup2FAModal({
    super.key,
    required this.accountTitle,
    required this.accountUsername,
    required this.totpService,
  });

  @override
  State<Setup2FAModal> createState() => _Setup2FAModalState();
}

class _Setup2FAModalState extends State<Setup2FAModal> {
  static const String _sampleBase32Secret = 'JBSWY3DPEHPK3PXP';

  final TextEditingController _secretController = TextEditingController();
  _SetupMode _mode = _SetupMode.qrScan;
  TotpToken? _scannedToken;
  String? _manualError;
  bool _manualValid = false;

  @override
  void dispose() {
    _secretController.dispose();
    super.dispose();
  }

  void _simulateQrScan() {
    final encodedIssuer = Uri.encodeComponent(widget.accountTitle);
    final encodedUser = Uri.encodeComponent(widget.accountUsername);
    final uri =
        'otpauth://totp/$encodedIssuer:$encodedUser'
        '?secret=$_sampleBase32Secret&issuer=$encodedIssuer&digits=6&period=30';
    final parsed = widget.totpService.parseOtpAuthUri(uri);
    setState(() {
      _scannedToken = parsed;
      _mode = _SetupMode.qrVerify;
    });
  }

  void _validateManualKey(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _manualError = null;
        _manualValid = false;
      });
      return;
    }
    try {
      normalizeTotpSecretBase32(trimmed);
      setState(() {
        _manualError = null;
        _manualValid = true;
      });
    } on FormatException {
      setState(() {
        _manualError = 'Invalid setup key. Use letters A-Z and numbers 2-7 only (no 0, 1, 8, or 9).';
        _manualValid = false;
      });
    }
  }

  Future<void> _pasteSecret() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = (data?.text ?? '').trim();
    if (!mounted) return;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Clipboard is empty.')));
      return;
    }
    _secretController.text = text;
    _secretController.selection = TextSelection.collapsed(offset: text.length);
    _validateManualKey(text);
  }

  void _submitManualKey() {
    final raw = _secretController.text;
    _validateManualKey(raw);
    if (!_manualValid) return;
    final token = TotpToken(
      issuer: widget.accountTitle,
      accountName: widget.accountUsername,
      secretKeyBase32: normalizeTotpSecretBase32(raw),
    );
    Navigator.of(context).pop(token);
  }

  @override
  Widget build(BuildContext context) {
    final showTabs = _mode != _SetupMode.qrVerify;
    final isQrTab =
        _mode == _SetupMode.qrScan || _mode == _SetupMode.cameraDenied;

    return Scaffold(
      backgroundColor: V3Palette.bg,
      appBar: AppBar(
        backgroundColor: V3Palette.header,
        foregroundColor: V3Palette.ink,
        automaticallyImplyLeading: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: const Border(
          bottom: BorderSide(color: V3Palette.border, width: 1.3),
        ),
        title: const Text(
          'Set up 2FA',
          style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700),
        ),
        actions: [
          Tooltip(
            message: 'Close',
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Material(
                  color: V3Palette.surface,
                  borderRadius: BorderRadius.circular(3),
                  child: InkWell(
                    key: const Key('setup_2fa_close_button'),
                    borderRadius: BorderRadius.circular(3),
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        border: Border.all(color: V3Palette.border, width: 1.2),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 18,
                        color: V3Palette.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showTabs) ...[
                Text(
                  widget.accountTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: V3Palette.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ModeTabButton(
                        key: const Key('setup_2fa_tab_qr'),
                        label: 'Scan QR',
                        active: isQrTab,
                        onTap: () => setState(() => _mode = _SetupMode.qrScan),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ModeTabButton(
                        key: const Key('setup_2fa_tab_manual'),
                        label: 'Manual key',
                        active: !isQrTab,
                        onTap: () =>
                            setState(() => _mode = _SetupMode.manualKey),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              switch (_mode) {
                _SetupMode.qrScan => _buildQrScanView(),
                _SetupMode.qrVerify => _buildQrVerifyView(),
                _SetupMode.cameraDenied => _buildCameraDeniedView(),
                _SetupMode.manualKey => _buildManualKeyView(),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQrScanView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          height: 220,
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F2),
            border: Border.all(color: V3Palette.border, width: 1.3),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Container(
              width: 150,
              height: 140,
              decoration: BoxDecoration(
                color: V3Palette.surface,
                border: Border.all(color: V3Palette.ink, width: 1.4),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Center(
                child: Text(
                  'Place QR code\ninside frame',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: V3Palette.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Open Security / 2FA settings on the website to show the QR code, then scan offline.',
          style: TextStyle(fontSize: 13, color: V3Palette.inkSecondary),
        ),
        const SizedBox(height: 18),
        AppButton(
          key: const Key('setup_2fa_scan_sample_button'),
          label: 'Scan sample QR',
          variant: AppButtonVariant.primary,
          fullWidth: true,
          onPressed: _simulateQrScan,
        ),
        const SizedBox(height: 10),
        AppButton(
          key: const Key('setup_2fa_simulate_denied_button'),
          label: 'Simulate camera denied',
          variant: AppButtonVariant.secondary,
          fullWidth: true,
          height: 42,
          onPressed: () => setState(() => _mode = _SetupMode.cameraDenied),
        ),
      ],
    );
  }

  Widget _buildQrVerifyView() {
    final token = _scannedToken;
    if (token == null) return _buildQrScanView();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const StatusBanner(message: 'QR code detected'),
        const SizedBox(height: 14),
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
              const Text(
                'Detected from QR code',
                style: TextStyle(fontSize: 12, color: V3Palette.inkMuted),
              ),
              const SizedBox(height: 6),
              Text(
                token.issuer,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: V3Palette.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                token.accountName,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: V3Palette.inkSecondary,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(color: V3Palette.borderLight, height: 1),
              const SizedBox(height: 10),
              Text(
                '${token.digits}-digit code Â· refreshes every ${token.periodSeconds}s (offline)',
                style: const TextStyle(fontSize: 12, color: V3Palette.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Check that this matches your account before saving it to TuDek.',
          style: TextStyle(fontSize: 13, color: V3Palette.inkSecondary),
        ),
        const SizedBox(height: 10),
        const Text(
          'After adding, enter a generated code on the website to finish 2FA setup.',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: V3Palette.ink,
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: AppButton(
                key: const Key('setup_2fa_scan_again_button'),
                label: 'Scan again',
                variant: AppButtonVariant.secondary,
                height: 46,
                onPressed: () => setState(() {
                  _scannedToken = null;
                  _mode = _SetupMode.qrScan;
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: AppButton(
                key: const Key('setup_2fa_add_qr_button'),
                label: 'Add authenticator',
                variant: AppButtonVariant.primary,
                height: 46,
                onPressed: () => Navigator.of(context).pop(token),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCameraDeniedView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F2F2),
            border: Border.all(color: V3Palette.border, width: 1.3),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            children: [
              const Text(
                'Camera access denied',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: V3Palette.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Allow camera in device settings, or enter the setup key manually.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: V3Palette.inkSecondary,
                ),
              ),
              const SizedBox(height: 20),
              AppButton(
                key: const Key('setup_2fa_enter_manual_button'),
                label: 'Enter setup key manually',
                variant: AppButtonVariant.primary,
                fullWidth: true,
                onPressed: () => setState(() => _mode = _SetupMode.manualKey),
              ),
              const SizedBox(height: 10),
              AppButton(
                key: const Key('setup_2fa_open_settings_button'),
                label: 'Open settings',
                variant: AppButtonVariant.secondary,
                fullWidth: true,
                height: 42,
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Camera permission settings opened (demo mode).',
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Find the QR or key in website 2FA settings.',
          style: TextStyle(fontSize: 12.5, color: V3Palette.inkMuted),
        ),
      ],
    );
  }

  Widget _buildManualKeyView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F7F7),
            border: Border.all(color: V3Palette.borderLight, width: 1),
            borderRadius: BorderRadius.circular(3),
          ),
          child: const Text(
            'Get the setup key or QR code from your website\'s Security or 2FA settings.',
            style: TextStyle(fontSize: 12.5, color: V3Palette.inkSecondary),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Setup key',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: V3Palette.ink,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('setup_key_field'),
                controller: _secretController,
                textCapitalization: TextCapitalization.characters,
                enableSuggestions: false,
                autocorrect: false,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13.5),
                decoration: InputDecoration(
                  hintText: 'e.g. JBSW Y3DP EHPK 3PXP',
                  filled: true,
                  fillColor: V3Palette.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(3),
                    borderSide: BorderSide(
                      color: _manualError != null
                          ? V3Palette.ink
                          : V3Palette.border,
                      width: _manualError != null ? 1.8 : 1.2,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(3),
                    borderSide: const BorderSide(
                      color: V3Palette.ink,
                      width: 1.8,
                    ),
                  ),
                ),
                onChanged: _validateManualKey,
              ),
            ),
            const SizedBox(width: 8),
            AppButton(
              key: const Key('setup_key_paste_button'),
              label: 'Paste',
              variant: AppButtonVariant.secondary,
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              onPressed: _pasteSecret,
            ),
          ],
        ),
        if (_manualError != null) InlineFieldError(message: _manualError!),
        const SizedBox(height: 20),
        AppButton(
          key: const Key('setup_2fa_add_manual_button'),
          label: 'Add authenticator',
          variant: _manualValid
              ? AppButtonVariant.primary
              : AppButtonVariant.disabled,
          fullWidth: true,
          height: 48,
          onPressed: _manualValid ? _submitManualKey : null,
        ),
        if (!_manualValid) ...[
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Fix key to clear error and enable Add',
              style: TextStyle(fontSize: 12, color: V3Palette.inkMuted),
            ),
          ),
        ],
      ],
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ModeTabButton({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? const Color(0xFFE8E8E8) : V3Palette.surface,
      borderRadius: BorderRadius.circular(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
        onTap: onTap,
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(
              color: active ? V3Palette.ink : V3Palette.border,
              width: active ? 1.8 : 1.1,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              color: V3Palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}
