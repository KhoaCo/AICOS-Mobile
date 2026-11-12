import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../create_order/customization_options.dart';

class MainOrderCard extends StatelessWidget {
  const MainOrderCard({required this.order, required this.onView, super.key});
  final MainOrder order;
  final VoidCallback onView;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onView,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.code,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'SpaceGrotesk',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Xem chi tiết',
                  onPressed: onView,
                  icon: const Icon(Icons.visibility_outlined),
                ),
              ],
            ),
            Text(order.serviceLabel),
            if (order.fulfillmentMode == 'CupV1')
              const Text('Phục vụ từng ly · Mở chi tiết để nhận / giao ly'),
            Text(mainTime(order.createdAt)),
            Text('${order.statusLabel} · ${order.paymentLabel}'),
            const SizedBox(height: 6),
            Text(
              formatOrderMoney(order.amount),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFamily: 'SpaceGrotesk',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
