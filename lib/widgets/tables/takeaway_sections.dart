import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../models/takeaway_order.dart';
import '../../theme/app_theme.dart';
import 'takeaway_area_card.dart';
import 'takeaway_order_card.dart';

class TakeawayAreaSection extends StatelessWidget {
  const TakeawayAreaSection({
    required this.orders,
    required this.onView,
    required this.onCreate,
    this.countsKnown = true,
    this.orderCount,
    this.readyCount,
    super.key,
  });

  final List<TakeawayOrder> orders;
  final VoidCallback onView;
  final bool countsKnown;
  final int? orderCount, readyCount;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final readyCount = orders
        .where((order) => order.barStatus == BarOrderStatus.completed)
        .length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 4,
                  backgroundColor: AppColors.primary,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'MANG VỀ (NHẬN TẠI QUẦY)',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  countsKnown
                      ? '${orderCount ?? orders.length} đơn'
                      : 'Chưa có số liệu',
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount:
                MediaQuery.textScalerOf(context).scale(14) > 14 * 1.2 ? 1 : 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent:
                146 +
                (MediaQuery.textScalerOf(context).scale(14) / 14 - 1).clamp(
                      0,
                      3,
                    ) *
                    64,
            children: [
              TakeawayAreaCard(
                type: TakeawayAreaCardType.orders,
                orderCount: orderCount ?? orders.length,
                countsKnown: countsKnown,
                readyCount: this.readyCount ?? readyCount,
                onPressed: onView,
              ),
              TakeawayAreaCard(
                type: TakeawayAreaCardType.create,
                onPressed: onCreate,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class TakeawayOrderSection extends StatelessWidget {
  const TakeawayOrderSection({
    required this.orders,
    required this.onView,
    required this.onCreate,
    super.key,
  });

  final List<TakeawayOrder> orders;
  final ValueChanged<TakeawayOrder> onView;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final readyCount = orders
        .where((order) => order.barStatus == BarOrderStatus.completed)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add_shopping_cart_outlined, size: 18),
            label: const Text('Tạo đơn mang về · Nhận tại quầy'),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(
              Icons.takeout_dining_outlined,
              color: AppColors.primary,
              size: 19,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'ĐƠN MANG VỀ',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${orders.length} đơn · $readyCount sẵn sàng',
              style: const TextStyle(color: AppColors.outline, fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 9),
        for (var index = 0; index < orders.length; index++) ...[
          if (index > 0) const SizedBox(height: 9),
          TakeawayOrderCard(
            order: orders[index],
            onView: () => onView(orders[index]),
          ),
        ],
      ],
    );
  }
}
