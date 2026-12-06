import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../theme/app_theme.dart';
import 'order_flow.dart';

/// The ways to start on the sales page, above the menu: a new order on an empty table, more drinks on a running session, and the
/// takeaway or counter order. The first two follow from the table in the bar above; the third is a choice.
class SalesModeTiles extends StatelessWidget {
  const SalesModeTiles({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final order = c.order;
    final table = order.table;
    // A session with no live order left is a table to start over.
    final hasGuests = table != null && c.hasGuests(table);
    final takeaway = order.takeaway;

    Widget tile(
      String key,
      IconData icon,
      String title,
      String subtitle, {
      required bool selected,
      VoidCallback? onTap,
    }) => Expanded(
      child: Material(
        color: selected ? AppColors.primaryFixed : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? AppColors.primaryContainer
                : AppColors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: Key(key),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              children: [
                Icon(icon, size: 22, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    void say(String message) => ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));

    return Row(
      children: [
        tile(
          'sales-mode-new',
          Icons.note_add_outlined,
          'Tạo đơn mới',
          'Đơn đầu tiên cho bàn trống',
          selected: !takeaway && table != null && !hasGuests,
          onTap: table == null || takeaway
              ? () => say('Chọn một bàn trống ở ô Bàn.')
              : null,
        ),
        const SizedBox(width: 10),
        tile(
          'sales-mode-more',
          Icons.add_circle_outline,
          'Gọi thêm món',
          'Thêm món vào phiên hiện tại',
          selected: !takeaway && table != null && hasGuests,
          onTap: table == null || takeaway
              ? () => say('Chọn một bàn đang có khách ở ô Bàn.')
              : null,
        ),
        const SizedBox(width: 10),
        tile(
          'sales-mode-takeaway',
          order.counter
              ? Icons.storefront_outlined
              : Icons.shopping_bag_outlined,
          order.counter ? 'Đơn tại quầy' : 'Đơn mang về',
          'Không gắn bàn, tên khách không bắt buộc',
          selected: takeaway,
          onTap: takeaway ? null : () => startTakeawayFlow(context, c),
        ),
      ],
    );
  }
}
