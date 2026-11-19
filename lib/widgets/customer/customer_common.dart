import 'package:flutter/material.dart';

import '../../models/customer_order.dart';
import '../../theme/app_theme.dart';

/// Small building blocks shared by the customer screens.

class CustomerSectionTitle extends StatelessWidget {
  const CustomerSectionTitle(
    this.title, {
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 18, 16, 8),
    super.key,
  });

  final String title;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.onSurface,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class CustomerEmptyState extends StatelessWidget {
  const CustomerEmptyState({
    required this.icon,
    required this.title,
    this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 48, color: AppColors.outline),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        if (message != null) ...[
          const SizedBox(height: 6),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 13,
              height: 18 / 13,
            ),
          ),
        ],
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

/// A coloured pill for an order state.
class CustomerStatusPill extends StatelessWidget {
  const CustomerStatusPill({required this.status, super.key});

  final CustomerOrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      CustomerOrderStatus.pendingPayment => (
        AppColors.secondaryFixed,
        AppColors.onSecondaryContainer,
      ),
      CustomerOrderStatus.waiting || CustomerOrderStatus.preparing => (
        AppColors.primaryFixed,
        AppColors.primary,
      ),
      CustomerOrderStatus.ready || CustomerOrderStatus.completed => (
        AppColors.tertiaryFixed,
        AppColors.tertiary,
      ),
      _ => (AppColors.errorContainer, AppColors.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Đã nhận → Đang pha → Sẵn sàng → Đã lấy/Đã phục vụ.
class CustomerOrderProgress extends StatelessWidget {
  const CustomerOrderProgress({required this.order, super.key});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    final last = order.type == CustomerOrderType.takeaway
        ? 'Đã lấy'
        : 'Đã phục vụ';
    final steps = ['Đã nhận', 'Đang pha', 'Sẵn sàng', last];
    final reached = switch (order.status) {
      CustomerOrderStatus.pendingPayment => -1,
      CustomerOrderStatus.waiting => 0,
      CustomerOrderStatus.preparing => 1,
      CustomerOrderStatus.ready => 2,
      CustomerOrderStatus.completed => 3,
      _ => -1,
    };
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == steps.length - 1 ? 0 : 4),
              child: Column(
                children: [
                  Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: i <= reached
                          ? AppColors.primaryContainer
                          : AppColors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    steps[i],
                    style: TextStyle(
                      color: i <= reached
                          ? AppColors.primary
                          : AppColors.outline,
                      fontSize: 11,
                      fontWeight: i == reached
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Snack bar with the app's colours.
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
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? AppColors.error : AppColors.primary,
      ),
    );
}

String customerTime(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String customerDate(DateTime time) =>
    '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}/${time.year} ${customerTime(time)}';
