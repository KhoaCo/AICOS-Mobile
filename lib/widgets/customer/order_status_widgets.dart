import 'package:flutter/material.dart';

import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

IconData orderStatusIcon(GuestOrderStatus status) => switch (status) {
  GuestOrderStatus.received => Icons.receipt_long_outlined,
  GuestOrderStatus.preparing => Icons.local_cafe_outlined,
  GuestOrderStatus.ready => Icons.notifications_active_outlined,
  GuestOrderStatus.served => Icons.check_circle_outline,
  GuestOrderStatus.cancelled => Icons.cancel_outlined,
};

Color orderStatusColor(GuestOrderStatus status) => switch (status) {
  GuestOrderStatus.received => AppColors.secondary,
  GuestOrderStatus.preparing => AppColors.primaryContainer,
  GuestOrderStatus.ready => AppColors.tertiary,
  GuestOrderStatus.served => AppColors.tertiary,
  GuestOrderStatus.cancelled => AppColors.error,
};

/// Status as icon + text (never colour alone).
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({required this.status, super.key});
  final GuestOrderStatus status;

  @override
  Widget build(BuildContext context) {
    final color = orderStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: .5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(orderStatusIcon(status), size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              status.label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// RECEIVED → PREPARING → READY → SERVED with the time of each step reached.
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({required this.order, super.key});
  final GuestOrder order;

  static const _steps = [
    GuestOrderStatus.received,
    GuestOrderStatus.preparing,
    GuestOrderStatus.ready,
    GuestOrderStatus.served,
  ];

  @override
  Widget build(BuildContext context) {
    if (order.status == GuestOrderStatus.cancelled) {
      return const Text(
        'Đơn đã bị hủy.',
        style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700),
      );
    }
    return Column(
      children: [
        for (final step in _steps)
          _Step(
            status: step,
            reached: order.status.rank >= step.rank,
            current: order.status == step,
            at: order.statusTimes[step],
            last: step == _steps.last,
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.status,
    required this.reached,
    required this.current,
    required this.at,
    required this.last,
  });
  final GuestOrderStatus status;
  final bool reached, current, last;
  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final color = reached ? orderStatusColor(status) : AppColors.outlineVariant;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Icon(
                  reached ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 20,
                  color: color,
                ),
                if (!last) Expanded(child: Container(width: 2, color: color)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '${status == GuestOrderStatus.received ? 'Đặt món thành công' : status.label}${at == null ? '' : ' · ${hourMinute(at!)}'}',
                style: TextStyle(
                  fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                  color: reached ? AppColors.onSurface : AppColors.outline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
