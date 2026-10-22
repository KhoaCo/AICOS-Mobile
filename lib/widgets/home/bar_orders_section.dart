import 'package:flutter/material.dart';

import '../../models/home_dashboard_data.dart';
import '../../theme/app_theme.dart';
import 'bar_order_card.dart';

class BarOrdersSection extends StatelessWidget {
  const BarOrdersSection({
    required this.orders,
    required this.totalCount,
    required this.onView,
    required this.onViewAll,
    super.key,
  });

  final List<BarOrder> orders;
  final int totalCount;
  final ValueChanged<BarOrder> onView;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.coffee_maker_outlined,
              color: AppColors.secondary,
              size: 20,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Theo dõi order tại Bar',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '$totalCount đơn',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        for (final order in orders)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: BarOrderCard(order: order, onPressed: () => onView(order)),
          ),
        if (totalCount > orders.length)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const ValueKey('bar-orders-view-all'),
              onPressed: onViewAll,
              icon: const Icon(Icons.list_alt_outlined, size: 18),
              label: Text('Xem tất cả ($totalCount)'),
            ),
          ),
      ],
    );
  }
}
