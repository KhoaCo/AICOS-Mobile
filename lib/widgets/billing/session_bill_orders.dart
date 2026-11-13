import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class SessionBillOrders extends StatelessWidget {
  const SessionBillOrders({
    required this.orders,
    required this.onOpenOrder,
    super.key,
  });
  final List<TableOrderRound> orders;
  final ValueChanged<TableOrderRound>? onOpenOrder;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: AppColors.surfaceContainerLowest,
    child: Column(
      children: [
        for (var index = 0; index < orders.length; index++) ...[
          if (index > 0)
            const Divider(height: 1, color: AppColors.outlineVariant),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 5,
            ),
            leading: const Icon(
              Icons.assignment_outlined,
              color: AppColors.primary,
              size: 28,
            ),
            title: Text(
              'Đơn ${orders[index].code}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${orders[index].orderedAt} · ${orders[index].itemCount} món',
                  style: const TextStyle(fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  _status(orders[index]),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: orders[index].fullyServed
                        ? AppColors.tertiary
                        : AppColors.secondary,
                  ),
                ),
              ],
            ),
            trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
            onTap: onOpenOrder == null
                ? null
                : () => onOpenOrder!(orders[index]),
          ),
        ],
      ],
    ),
  );

  static String _status(TableOrderRound order) {
    if (order.isCancelled) return 'Đã hủy';
    if (order.fullyServed) return 'Đã phục vụ';
    if (order.fulfillmentMode != 'WholeOrder') return 'Theo dõi từng ly';
    return switch (order.barStatus) {
      BarOrderStatus.preparing => 'Đang pha chế',
      BarOrderStatus.completed =>
        order.servingLabel == 'Chờ phục vụ'
            ? 'Sẵn sàng phục vụ'
            : 'Bar đã xong',
      BarOrderStatus.waiting => 'Chờ pha chế',
    };
  }
}
