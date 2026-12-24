import 'package:flutter/material.dart';

class AppColors {
  static const Color bg = Color(0xFFFFFFFF);
  static const Color header = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceTint = Color(0xFFF6F6F6);
  static const Color primary = Color(0xFF111111);
  static const Color ink = Color(0xFF111111);
  static const Color inkSecondary = Color(0xFF525252);
  static const Color inkMuted = Color(0xFF595959);
  static const Color borderLight = Color(0xFFE5E5E5);
  static const Color ringTrack = Color(0xFFE5E5E5);
  static const Color dotActive = Color(0xFF16A34A);
  static const Color dotAlert = Color(0xFFDC2626);
}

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
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    const shape = RoundedRectangleBorder(borderRadius: BorderRadius.zero);

    final Widget content = fullWidth && isPrimary
        ? Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward, size: 16),
            ],
          )
        : Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: isPrimary || isDestructive
                  ? FontWeight.w700
                  : FontWeight.w600,
              letterSpacing: 0.2,
            ),
          );

    final Widget button = isPrimary
        ? ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              minimumSize: Size(44, height),
              tapTargetSize: MaterialTapTargetSize.padded,
              shape: shape,
            ),
            child: content,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: isDestructive ? AppColors.dotAlert : AppColors.ink,
              side: BorderSide(
                color: isDestructive ? AppColors.ink : AppColors.borderLight,
                width: isDestructive ? 1.5 : 1.2,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: Size(44, height),
              tapTargetSize: MaterialTapTargetSize.padded,
              shape: shape,
            ),
            child: content,
          );

    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}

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
        border: Border.all(color: AppColors.ink, width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: AppColors.dotActive,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Dismiss',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              iconSize: 16,
              icon: const Icon(Icons.close, color: AppColors.ink),
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String label;
  final bool isWarning;

  const StatusBadge({super.key, required this.label, required this.isWarning});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isWarning ? AppColors.surface : AppColors.surfaceTint,
        border: Border.all(
          color: isWarning ? AppColors.ink : AppColors.borderLight,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: isWarning ? AppColors.dotAlert : AppColors.dotActive,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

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
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.borderLight, width: 1),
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
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    usernameOrEmail,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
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
            const Icon(Icons.arrow_forward, color: AppColors.ink, size: 18),
          ],
        ),
      ),
    );
  }
}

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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: AppColors.ink, width: 1.5),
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
