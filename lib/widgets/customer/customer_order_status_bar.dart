import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';

/// A slim bar above the navigation that follows the drinks being made: the newest open order, its status and three steps of
/// progress. It shows only the real status (the shop gives no time estimate, so none is shown), and it goes away when every order is
/// served or cancelled. Tapping it opens the orders.
class CustomerOrderStatusBar extends StatelessWidget {
  const CustomerOrderStatusBar({
    required this.hub,
    required this.onOpen,
    super.key,
  });

  final CustomerHub hub;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hub.orders, hub.liveOrders]),
    builder: (context, _) {
      // The table's rounds first (newest round first), then the member's counter, take-away and pre-orders; an order the table already
      // lists is not counted twice.
      final open = <({String code, GuestOrderStatus status})>[
        for (final order in hub.orders.orders)
          if (order.status != GuestOrderStatus.served &&
              order.status != GuestOrderStatus.cancelled)
            (code: order.code, status: order.status),
      ];
      for (final live in hub.liveOrders.orders) {
        if (open.every((o) => o.code != live.code)) {
          open.add((code: live.code, status: live.status));
        }
      }
      if (open.isEmpty) return const SizedBox.shrink();
      final order = open.first;
      final steps = switch (order.status) {
        GuestOrderStatus.received => 1,
        GuestOrderStatus.preparing => 2,
        _ => 3,
      };
      final more = open.length - 1;
      // A bar that stays on every tab must not grow with the text size, or it would push the page off the screen.
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Material(
          key: const ValueKey('order-status-bar'),
          color: AppColors.surface,
          shape: const Border(top: BorderSide(color: AppColors.outlineVariant)),
          child: Semantics(
            button: true,
            label:
                'Đơn ${order.code}, ${order.status.label}'
                '${more > 0 ? ', còn $more đơn khác' : ''}. Mở danh sách đơn',
            excludeSemantics: true,
            child: InkWell(
              onTap: onOpen,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: order.status == GuestOrderStatus.ready
                              ? AppColors.tertiary
                              : AppColors.secondaryContainer,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // One line: the code, the status and, when there are more, how many. It is cut with «…» rather than wrapped.
                            Text.rich(
                              key: const ValueKey('order-status-label'),
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Đơn ${order.code}',
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' · ${order.status.label}',
                                    style: const TextStyle(
                                      color: AppColors.secondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (more > 0)
                                    TextSpan(
                                      text: ' · +$more đơn khác',
                                      style: const TextStyle(
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14),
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
                      const Icon(Icons.chevron_right, color: AppColors.outline),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
