// FILE: app_widgets.dart
// PURPOSE: Shared monochrome UI widgets built with standard Flutter widgets.

import 'package:flutter/material.dart';

class AppColors {
  static const Color bg = Color(0xFFFFFFFF);
  static const Color header = Color(0xFFF0F0F0);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceTint = Color(0xFFF4F4F4);
  static const Color surfaceMuted = Color(0xFFEAEAEA);
  static const Color primary = Color(0xFF1F1F1F);
  static const Color ink = Color(0xFF111111);
  static const Color inkSecondary = Color(0xFF444444);
  static const Color inkMuted = Color(0xFF555555);
  static const Color border = Color(0xFF333333);
  static const Color borderLight = Color(0xFFCCCCCC);
  static const Color ringTrack = Color(0xFFD4D4D4);
}

/// Primary (filled dark) or secondary/destructive (outlined) button.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final bool isDestructive;
  final bool fullWidth;
  final double height;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isPrimary = true,
    this.isDestructive = false,
    this.fullWidth = false,
    this.height = 44,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(4));

    final Widget button = isPrimary
        ? ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: Size(0, height),
              shape: shape,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.ink,
              side: BorderSide(
                color: isDestructive ? AppColors.ink : AppColors.border,
                width: isDestructive ? 1.5 : 1.2,
              ),
              minimumSize: Size(0, height),
              shape: shape,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: isDestructive ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          );

    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Notice banner shown at the top of a screen after an action.
class StatusBanner extends StatelessWidget {
  final String message;
  final VoidCallback? onDismiss;

  const StatusBanner({super.key, required this.message, this.onDismiss});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        border: Border.all(color: AppColors.border, width: 1.2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          const Icon(Icons.check, size: 16, color: AppColors.ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Dismiss',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              iconSize: 16,
              icon: const Icon(Icons.close, color: AppColors.ink),
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }
}

/// Small tag showing password/2FA status or point deduction.
class StatusBadge extends StatelessWidget {
  final String label;
  final bool isWarning;

  const StatusBadge({
    super.key,
    required this.label,
    required this.isWarning,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isWarning ? AppColors.surface : AppColors.surfaceMuted,
        border: Border.all(
          color: isWarning ? AppColors.ink : AppColors.border,
          width: 1,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
    );
  }
}

/// Account card displayed on HomeScreen.
class AccountTile extends StatelessWidget {
  final String title;
  final String usernameOrEmail;
  final bool isWeak;
  final bool hasAuthenticator;
  final VoidCallback onTap;

  const AccountTile({
    super.key,
    required this.title,
    required this.usernameOrEmail,
    required this.isWeak,
    required this.hasAuthenticator,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.border, width: 1.3),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    usernameOrEmail,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (isWeak)
                        const StatusBadge(
                          label: '! Weak password',
                          isWarning: true,
                        ),
                      StatusBadge(
                        label: hasAuthenticator
                            ? '✓ Authenticator'
                            : '! No authenticator',
                        isWarning: !hasAuthenticator,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.ink, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Confirmation AlertDialog for destructive actions (Remove 2FA / Delete).
Future<bool> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String accountName,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: const BorderSide(color: AppColors.ink, width: 1.5),
      ),
      title: Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            accountName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.inkSecondary,
            ),
          ),
        ],
      ),
      actions: [
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                isPrimary: false,
                onPressed: () => Navigator.of(dialogContext).pop(false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                label: confirmLabel,
                isPrimary: false,
                isDestructive: true,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return result ?? false;
}
