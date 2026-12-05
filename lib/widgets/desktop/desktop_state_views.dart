import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// A centred message that scrolls instead of overflowing in a short window (a loading failure, an empty list, a missing capability).
class DesktopMessageView extends StatelessWidget {
  const DesktopMessageView({
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.busy = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  else
                    Icon(icon, size: 40, color: AppColors.outline),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      message!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (actionLabel != null) ...[
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: busy ? null : onAction,
                      child: Text(actionLabel!),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// An inline result of the last action: a confirmation or a problem. It only explains; it never blocks the screen.
class DesktopBanner extends StatelessWidget {
  const DesktopBanner({
    required this.message,
    this.onClose,
    this.isError = false,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String message;
  final VoidCallback? onClose;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
    decoration: BoxDecoration(
      color: isError ? AppColors.errorContainer : AppColors.tertiaryFixed,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Icon(
          isError ? Icons.error_outline : Icons.check_circle_outline,
          size: 18,
          color: isError ? AppColors.onErrorContainer : AppColors.tertiary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              fontSize: 13,
              color: isError ? AppColors.onErrorContainer : AppColors.tertiary,
            ),
          ),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
        if (onClose != null)
          IconButton(
            tooltip: 'Đóng thông báo',
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
            icon: const Icon(Icons.close, size: 16),
          )
        else
          const SizedBox(height: 40),
      ],
    ),
  );
}

/// A small coloured label (status, count, Demo mode).
class DesktopChip extends StatelessWidget {
  const DesktopChip(this.text, {this.color, this.onColor, super.key});

  final String text;
  final Color? color;
  final Color? onColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color ?? AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: onColor ?? AppColors.onSurfaceVariant,
      ),
    ),
  );
}

/// A bordered, rounded surface holding one panel of a workspace.
class DesktopPanel extends StatelessWidget {
  const DesktopPanel({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
  );
}
