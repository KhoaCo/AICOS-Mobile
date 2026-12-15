import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/table_activity.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// "Lịch sử thao tác" of a table's session, built from the times the Backend gave (session, orders, payment). Nothing is invented.
class TableHistoryTab extends StatelessWidget {
  const TableHistoryTab({
    required this.controller,
    required this.session,
    super.key,
  });
  final DesktopCashierController controller;
  final MainTableSession session;

  IconData _icon(TableActivityKind kind) => switch (kind) {
    TableActivityKind.opened => Icons.login,
    TableActivityKind.billRequested => Icons.receipt_long_outlined,
    TableActivityKind.ordered => Icons.add_shopping_cart,
    TableActivityKind.ready => Icons.coffee_outlined,
    TableActivityKind.delivered => Icons.room_service_outlined,
    TableActivityKind.paid => Icons.payments_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final events = tableActivity(
      session: session,
      orders: controller.sessionOrders,
      bill: controller.bill,
    );
    return Column(
      key: const Key('table-history'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, event) in events.indexed)
          Padding(
            key: Key('table-history-$i'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_icon(event.kind), size: 20, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (event.detail != null)
                        Text(
                          event.detail!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      Text(
                        mainTime(event.time),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const Text(
          'Chỉ gồm các bước hệ thống ghi giờ (mở phiên, gửi đơn, hoàn tất, giao món, thanh toán). Giảm giá và hủy đơn không có giờ nên không liệt kê.',
          key: Key('table-history-note'),
          style: TextStyle(fontSize: 12, color: AppColors.outline),
        ),
      ],
    );
  }
}
