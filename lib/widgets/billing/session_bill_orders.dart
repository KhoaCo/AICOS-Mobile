import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import '../../models/session_bill_view.dart';
import '../table_detail/order_item_tile.dart';

class SessionBillOrders extends StatelessWidget {
  const SessionBillOrders({
    required this.orders,
    required this.onOpenOrder,
    this.lines,
    super.key,
  });
  final List<TableOrderRound> orders;
  final ValueChanged<TableOrderRound>? onOpenOrder;
  final List<SessionBillLine>? lines;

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
          if ((lines
                  ?.where((line) => line.order.code == orders[index].code)
                  .isNotEmpty ??
              orders[index].items.isNotEmpty))
            ExpansionTile(
              title: const Text(
                'Xem món trong đơn',
                style: TextStyle(fontSize: 12),
              ),
              childrenPadding: const EdgeInsets.all(12),
              children: [
                for (final item
                    in lines == null
                        ? orders[index].items
                        : lines!
                              .where(
                                (line) => line.order.code == orders[index].code,
                              )
                              .map((line) => line.item))
                  OrderItemTile(
                    item: item,
                    showStatus: false,
                    nameMaxLines: null,
                  ),
              ],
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
