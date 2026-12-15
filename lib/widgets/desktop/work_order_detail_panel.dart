import 'package:flutter/material.dart';

import '../../desktop/work_orders.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'order_detail_panel.dart' show orderItemExtras;
import 'work_orders_table.dart';

/// One table order on the Đơn hàng page, from what the order list says: its drinks, the total, and the two ways on (the table's bill, or
/// more drinks for that table). A table order is paid with the session's bill, so no money is taken here. [onBack] (a narrow window)
/// goes back to the list.
class WorkOrderDetailPanel extends StatelessWidget {
  const WorkOrderDetailPanel({
    required this.order,
    this.onOpenBill,
    this.onAddItems,
    this.onBack,
    super.key,
  });
  final MainOrder order;
  final VoidCallback? onOpenBill, onAddItems, onBack;

  /// Who took the order: a table order with no cashier on it was sent by the guest from the QR on the table.
  String get _source => order.cashierId == null
      ? 'Quét QR tại bàn'
      : 'Thu ngân${order.cashierName == null ? '' : ' ${order.cashierName}'} tạo đơn';

  @override
  Widget build(BuildContext context) {
    final o = order;
    final status = WorkStatus.of(o);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('work-detail-back'),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Danh sách đơn'),
              ),
            ),
          Expanded(
            child: ListView(
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Chi tiết đơn ${o.code}',
                      key: const Key('work-detail-title'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    workStatusChip(
                      status,
                      key: const Key('work-detail-status'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${o.serviceLabel} • Tại chỗ${o.sessionId == null ? '' : ' • Phiên #${shortId(o.sessionId)}'}',
                  key: const Key('work-detail-place'),
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Text(
                  'Tạo lúc: ${mainTime(o.createdAt)}',
                  key: const Key('work-detail-created'),
                ),
                Text('Nguồn: $_source', key: const Key('work-detail-source')),
                // The Backend has no "accept" step for the cashier: the Bar takes the order on its own screen.
                if (status == WorkStatus.waiting)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Đang chờ Bar nhận trên màn hình pha chế. Thu ngân không cần bấm nhận đơn.',
                      key: Key('work-detail-hint'),
                      style: TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  ),
                const Divider(height: 24),
                if (o.items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'Hệ thống chưa gửi danh sách món của đơn này.',
                        style: TextStyle(color: AppColors.onSurfaceVariant),
                      ),
                    ),
                  ),
                for (final item in o.items) _ItemLine(item: item),
              ],
            ),
          ),
          const Divider(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tổng đơn',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              Text(
                formatVnd(o.amount),
                key: const Key('work-detail-total'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              o.tableCode == null
                  ? 'Đơn tại chỗ thanh toán theo Bill phiên bàn.'
                  : 'Đơn tại chỗ thanh toán theo Bill phiên bàn ${o.tableCode}.',
              key: const Key('work-detail-bill-note'),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          if (onOpenBill != null || onAddItems != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onOpenBill != null)
                  FilledButton(
                    key: const Key('work-open-bill'),
                    onPressed: onOpenBill,
                    child: const Text('Mở Bill phiên bàn'),
                  ),
                if (onAddItems != null)
                  OutlinedButton(
                    key: const Key('work-add-items'),
                    onPressed: onAddItems,
                    child: const Text('Gọi thêm món'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ItemLine extends StatelessWidget {
  const _ItemLine({required this.item});
  final JsonObject item;

  @override
  Widget build(BuildContext context) {
    final extras = orderItemExtras(item);
    final quantity = item['quantity'] is num
        ? (item['quantity'] as num).toInt()
        : 1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '${quantity}x',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item['productName'] ?? 'Món'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (extras != null)
                  Text(
                    extras,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (item['totalPrice'] is num)
            Text(
              formatVnd((item['totalPrice'] as num).toInt()),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
        ],
      ),
    );
  }
}
