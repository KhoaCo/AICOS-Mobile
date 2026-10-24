import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class BarStatusNotices extends StatelessWidget {
  const BarStatusNotices({
    required this.orders,
    this.showBillingStatus = true,
    super.key,
  });

  final List<TableOrderRound> orders;
  final bool showBillingStatus;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var index = 0; index < orders.length; index++) ...[
          if (index > 0) const SizedBox(height: 7),
          _Notice(
            index: index,
            order: orders[index],
            showBillingStatus: showBillingStatus,
          ),
        ],
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.index,
    required this.order,
    required this.showBillingStatus,
  });

  final int index;
  final TableOrderRound order;
  final bool showBillingStatus;

  @override
  Widget build(BuildContext context) {
    final completed = order.barStatus == BarOrderStatus.completed;
    final color = completed ? AppColors.tertiary : AppColors.secondary;
    final background = completed
        ? AppColors.tertiary
        : AppColors.secondaryContainer.withValues(alpha: .2);
    final foreground = completed ? Colors.white : AppColors.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: completed
            ? null
            : Border.all(
                color: AppColors.secondaryContainer.withValues(alpha: .55),
              ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            completed
                ? Icons.room_service_outlined
                : Icons.coffee_maker_outlined,
            color: completed ? AppColors.tertiaryFixed : color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Lượt ${index + 1}: ${order.barStatus.label}',
                  style: TextStyle(
                    color: completed ? AppColors.tertiaryFixed : color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _description,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get _description {
    if (!showBillingStatus) {
      return 'Trạng thái pha chế từ Ordering · Bill và thanh toán đang chờ Billing API.';
    }
    final bill = order.bill;
    if (bill == null) {
      return 'Bill: ${BillPrintStatus.notIssued.label} · Thanh toán: ${PaymentStatus.unpaid.label}.';
    }
    return 'Bill ${bill.code}: ${bill.printStatus.label} · Thanh toán: ${bill.paymentStatus.label}.';
  }
}
