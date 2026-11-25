import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Shared loading / empty / error / offline views for every Guest/Customer screen.
class CustomerLoadingView extends StatelessWidget {
  const CustomerLoadingView({this.label = 'Đang tải…', super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(label, style: const TextStyle(color: AppColors.outline)),
        ],
      ),
    ),
  );
}

class CustomerEmptyView extends StatelessWidget {
  const CustomerEmptyView({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });
  final IconData icon;
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.outline),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Error with a retry button; [offline] switches the icon/title for connection problems.
class CustomerErrorView extends StatelessWidget {
  const CustomerErrorView({
    required this.message,
    required this.onRetry,
    super.key,
  });
  final String message;
  final VoidCallback onRetry;

  bool get _offline => message.contains('kết nối mạng');

  @override
  Widget build(BuildContext context) => CustomerEmptyView(
    icon: _offline ? Icons.wifi_off_outlined : Icons.error_outline,
    title: _offline ? 'Đang ngoại tuyến' : 'Chưa tải được dữ liệu',
    message: message,
    actionLabel: 'Thử lại',
    onAction: onRetry,
  );
}

/// Marks Demo-only surfaces so fixtures are never mistaken for the real system.
class DemoBadge extends StatelessWidget {
  const DemoBadge({this.label = 'DEMO', super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.secondaryContainer.withValues(alpha: .5),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: AppColors.onSecondaryContainer,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: .4,
      ),
    ),
  );
}

/// Centers content and caps its width on tablets so forms and lists never stretch edge to edge.
class CustomerContentBox extends StatelessWidget {
  const CustomerContentBox({
    required this.child,
    this.maxWidth = 1100,
    super.key,
  });
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Modal sheet with the same look everywhere; width is capped on tablets and the body scrolls with the keyboard.
Future<T?> showCustomerSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: Colors.white,
  constraints: const BoxConstraints(maxWidth: 640),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: builder,
);

void showCustomerMessage(
  BuildContext context,
  String message, {
  bool error = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.error : AppColors.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Honest "not available yet" notice for a capability the current data source does not provide.
Future<void> showFeatureUnavailable(BuildContext context, String feature) =>
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.cloud_off_outlined, color: AppColors.primary),
        title: const Text('Chưa khả dụng'),
        content: Text(
          '$feature chưa khả dụng ở bản kết nối Backend thật. '
          'Bạn vẫn xem được thực đơn và thông tin chi nhánh.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
