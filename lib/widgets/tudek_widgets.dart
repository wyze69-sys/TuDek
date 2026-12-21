import 'package:flutter/material.dart';

class V3Palette {
  static const bg = Color(0xFFF7F7F5);
  static const header = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceTint = Color(0xFFF1F1EE);
  static const ink = Color(0xFF202020);
  static const inkSecondary = Color(0xFF545454);
  static const inkMuted = Color(0xFF777777);
  static const border = Color(0xFF8A8A85);
  static const borderLight = Color(0xFFD5D5CF);
}

enum AppButtonVariant { primary, secondary, destructive, disabled }

class AppButton extends StatelessWidget {
  final String label;
  final AppButtonVariant variant;
  final double height;
  final double fontSize;
  final EdgeInsetsGeometry padding;
  final bool fullWidth;
  final VoidCallback? onPressed;

  const AppButton({
    super.key,
    required this.label,
    this.variant = AppButtonVariant.primary,
    this.height = 44,
    this.fontSize = 14,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.fullWidth = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = variant == AppButtonVariant.disabled || onPressed == null;
    final foreground =
        variant == AppButtonVariant.primary ||
            variant == AppButtonVariant.destructive
        ? Colors.white
        : V3Palette.ink;
    final background = disabled
        ? V3Palette.borderLight
        : variant == AppButtonVariant.primary
        ? V3Palette.ink
        : variant == AppButtonVariant.destructive
        ? const Color(0xFF8A3030)
        : V3Palette.surface;

    final button = SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: disabled ? null : onPressed,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: V3Palette.borderLight,
          disabledForegroundColor: V3Palette.inkMuted,
          padding: padding,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(3),
            side: variant == AppButtonVariant.secondary
                ? const BorderSide(color: V3Palette.border)
                : BorderSide.none,
          ),
          textStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      ),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class StatusBadge extends StatelessWidget {
  final String label;
  final bool isWarning;
  final double fontSize;

  const StatusBadge({
    super.key,
    required this.label,
    this.isWarning = false,
    this.fontSize = 11,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: V3Palette.surface,
        border: Border.all(color: V3Palette.border),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: V3Palette.ink,
        ),
      ),
    );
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
        color: V3Palette.surfaceTint,
        border: Border.all(color: V3Palette.border),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: V3Palette.ink,
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 18),
              tooltip: 'Dismiss',
            ),
        ],
      ),
    );
  }
}

class InlineFieldError extends StatelessWidget {
  final String message;

  const InlineFieldError({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        '! $message',
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: V3Palette.ink,
        ),
      ),
    );
  }
}

class HealthRing extends StatelessWidget {
  final double progress;
  final double size;
  final double strokeWidth;
  final Widget child;

  const HealthRing({
    super.key,
    required this.progress,
    required this.size,
    required this.strokeWidth,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            strokeWidth: strokeWidth,
            color: V3Palette.ink,
            backgroundColor: V3Palette.borderLight,
          ),
          child,
        ],
      ),
    );
  }
}

class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: V3Palette.inkMuted),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: V3Palette.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: V3Palette.inkMuted),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> showTuDekConfirmDialog({
  required BuildContext context,
  required String title,
  String? affectedAccount,
  required String message,
  String? warningNote,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (affectedAccount != null)
            Text(
              affectedAccount,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          if (affectedAccount != null) const SizedBox(height: 8),
          Text(message),
          if (warningNote != null) ...[
            const SizedBox(height: 10),
            Text(
              warningNote,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelLabel),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  ).then((value) => value ?? false);
}
