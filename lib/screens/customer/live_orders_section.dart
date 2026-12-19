import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';

/// "Đơn của bạn đang làm": the signed-in member's open orders that did not come from this table, such as an order the shop took at the
/// counter for them, a take-away or a pre-order that is being made. It shows the status the shop holds; nothing is guessed.
class LiveOrdersSection extends StatelessWidget {
  const LiveOrdersSection({required this.hub, super.key});
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hub.liveOrders, hub.orders]),
    builder: (context, _) {
      // An order the table already lists is shown there, not twice.
      final tableCodes = {for (final o in hub.orders.orders) o.code};
      final items = [
        for (final o in hub.liveOrders.orders)
          if (!tableCodes.contains(o.code)) o,
      ];
      if (items.isEmpty) return const SizedBox.shrink();
      return Container(
        key: const ValueKey('live-orders-section'),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.local_cafe_outlined, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Đơn của bạn đang làm',
                    maxLines: 2,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
              ],
            ),
            for (final order in items) _LiveOrderRow(order: order),
          ],
        ),
      );
    },
  );
}

class _LiveOrderRow extends StatelessWidget {
  const _LiveOrderRow({required this.order});
  final CustomerLiveOrder order;

  @override
  Widget build(BuildContext context) {
    final steps = switch (order.status) {
      GuestOrderStatus.received => 1,
      GuestOrderStatus.preparing => 2,
      _ => 3,
    };
    return Padding(
      key: ValueKey('live-order-${order.code}'),
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        label: 'Đơn ${order.code}, ${order.kind.label}, ${order.status.label}',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Đơn ${order.code}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    order.kind.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${order.status.label} · ${order.branchName}',
              key: ValueKey('live-order-status-${order.code}'),
              style: const TextStyle(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: i < steps
                            ? AppColors.secondaryContainer
                            : AppColors.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
