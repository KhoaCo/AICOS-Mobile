import 'package:flutter/material.dart';

import '../../desktop/desktop_orders_controller.dart';
import '../../desktop/desktop_takeaway_controller.dart' show pickupNameFromNote;
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'orders_table.dart';

String _method(Object? m) => switch (m) {
  'Cash' => 'Tiền mặt',
  'Transfer' => 'Chuyển khoản',
  'QR' => 'QR',
  'PayOS' => 'payOS',
  'EWallet' => 'Ví điện tử',
  null => 'Chưa rõ',
  _ => '$m',
};

String _paymentState(Object? s) => switch (s) {
  'Succeeded' => 'Thành công',
  'Pending' => 'Đang chờ',
  'Failed' => 'Thất bại',
  'Cancelled' => 'Đã hủy',
  'Expired' => 'Hết hạn',
  null => 'Chưa rõ',
  _ => '$s',
};

/// The options and the note of an item line, as the Backend reports them (nothing is invented).
String? orderItemExtras(JsonObject item) {
  final options = item['options'];
  final names = [
    if (options is List)
      for (final o in options)
        if (o is Map && o['name'] is String) o['name'] as String,
    if (item['note'] is String && (item['note'] as String).trim().isNotEmpty)
      (item['note'] as String).trim(),
  ];
  return names.isEmpty ? null : names.join(', ');
}

/// One order in detail: what it is and who took it, the items, the amounts, how it was paid and the transactions the Backend lists.
/// [onOpenOriginal] goes to where the order lives (the table, or the takeaway list). Reads only.
class OrderDetailPanel extends StatelessWidget {
  const OrderDetailPanel({
    required this.history,
    required this.onOpenOriginal,
    required this.onPrint,
    this.onBack,
    super.key,
  });
  final DesktopOrdersController history;
  final void Function(MainOrder order) onOpenOriginal;

  /// Opens the K80 preview of a takeaway or counter order (a table order has no receipt of its own: its bill is the session's).
  final void Function(MainOrder order) onPrint;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final h = history;
    final order = h.detail;
    if (h.selectedId == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một đơn',
        message: 'Món, số tiền và giao dịch của đơn hiện ở đây.',
      );
    }
    if (order == null) {
      return h.detailMessage != null
          ? DesktopMessageView(
              icon: Icons.cloud_off_outlined,
              title: 'Chưa mở được đơn',
              message: h.detailMessage,
              actionLabel: 'Thử lại',
              onAction: h.reloadDetail,
            )
          : const DesktopMessageView(
              icon: Icons.hourglass_empty,
              title: 'Đang tải đơn…',
              busy: true,
            );
    }
    final settlement = h.settlement;
    // A table order is paid on the bill of the whole table, so the Backend holds no payment of its own for it and its settlement still reads
    // "awaiting payment". When the order itself is Paid, say where it was paid instead of that.
    final paidOnTableBill =
        settlement != null &&
        settlement.state == 'AwaitingPayment' &&
        order.paymentStatus == 'Paid' &&
        order.sessionId != null &&
        h.payments.isEmpty;
    final name = pickupNameFromNote(order.note);
    // A cancelled order shows what became of its money here (its state is the chip below the time).
    final (chipLabel, chipBackground, chipForeground) = order.isVoid
        ? (
            ordersMethod(order),
            AppColors.surfaceContainerHigh,
            AppColors.onSurfaceVariant,
          )
        : ordersPaymentChip(order);
    final method = order.methodLabel;
    final meta = const TextStyle(
      fontSize: 13,
      height: 1.4,
      color: AppColors.onSurfaceVariant,
    );
    final content = Scrollbar(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        children: [
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('orders-detail-back'),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Danh sách đơn'),
              ),
            ),
          const Text(
            'Chi tiết hóa đơn',
            key: Key('orders-title'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          // The code is one line that shrinks to fit, never one that breaks in the middle of the number.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '#${order.code}',
              key: const Key('orders-code'),
              maxLines: 1,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              DesktopChip(
                chipLabel,
                color: chipBackground,
                onColor: chipForeground,
              ),
              DesktopChip(order.statusLabel),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    ordersPlace(order, counter: h.isCounter(order)),
                    if (order.type == 'DineIn') 'Tại chỗ',
                    ?name,
                    if (order.sessionId != null)
                      'Phiên #${shortId(order.sessionId)}',
                  ].join(' • '),
                  key: const Key('orders-place'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                if (order.cashierName != null)
                  Text('Thu ngân: ${order.cashierName}', style: meta),
                Text('Thời gian: ${mainTime(order.createdAt)}', style: meta),
                if (order.deliveredAt != null)
                  Text(
                    'Giao món lúc: ${mainTime(order.deliveredAt!)}',
                    style: meta,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (h.detailLoading) const LinearProgressIndicator(),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${item['quantity'] ?? '?'}x',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item['productName'] ?? 'Món'}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (orderItemExtras(item) case final extras?)
                          Text(
                            '($extras)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (item['totalPrice'] is num)
                    Text(
                      formatVnd((item['totalPrice'] as num).toInt()),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                _Amount('Tạm tính', order.originalAmount ?? order.amount),
                _Amount('Giảm giá', -(order.discountAmount ?? 0)),
                const Divider(height: 16),
                _Amount('Tổng cộng', order.amount, bold: true),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            key: const Key('orders-payment-box'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF1DD),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFEBD9B4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Phương thức: ${method ?? (order.paymentStatus == 'Paid' ? 'Chưa rõ (hệ thống không nêu)' : order.paymentLabel)}',
                  key: const Key('orders-method'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (settlement != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '${paidOnTableBill ? 'Đã thanh toán theo hóa đơn chung của bàn' : settlement.label}${settlement.netReceived > 0 ? ' · đã ghi nhận ${formatVnd(settlement.netReceived)}' : ''}',
                      key: const Key('orders-settlement'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 16, bottom: 8),
            child: Text(
              'Giao dịch',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ),
          if (h.paymentsError != null)
            Text(
              h.paymentsError!,
              key: const Key('orders-payments-error'),
              style: const TextStyle(color: AppColors.error),
            ),
          if (h.paymentsError == null && h.payments.isEmpty)
            Text(
              order.sessionId == null
                  ? 'Chưa có giao dịch nào cho đơn này.'
                  : order.paymentStatus == 'Paid'
                  ? 'Đơn này được trả chung trên hóa đơn của cả bàn nên không có giao dịch riêng.'
                  : 'Đơn này chưa thanh toán. Tiền được thu chung trên hóa đơn của bàn.',
              key: const Key('orders-no-payments'),
              style: meta,
            ),
          for (final row in h.payments)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_method(row['method'])} · ${_paymentState(row['status'])}'
                    '${row['amount'] is num ? ' · ${formatVnd((row['amount'] as num).toInt())}' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (row['transactionRef'] is String)
                    Text(
                      'Mã: ${row['transactionRef']}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          if (order.type != 'Takeaway')
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Đơn tại bàn: bill của cả phiên được in ở chi tiết bàn (Sơ đồ bàn).',
                key: Key('orders-print-hint'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
    // The buttons stay at the foot of the panel instead of at the end of a long list, so they are always in reach.
    return Column(
      children: [
        Expanded(child: content),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.outlineVariant)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (order.type == 'Takeaway')
                FilledButton.icon(
                  key: const Key('orders-print'),
                  onPressed: () => onPrint(order),
                  icon: const Icon(Icons.print_outlined, size: 18),
                  label: const Text('In bill'),
                ),
              OutlinedButton.icon(
                key: const Key('orders-open-original'),
                onPressed: () => onOpenOriginal(order),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(
                  order.type == 'DineIn'
                      ? 'Xem đơn gốc ở sơ đồ bàn'
                      : 'Xem đơn gốc',
                ),
              ),
              if (!h.detailLoading)
                OutlinedButton.icon(
                  key: const Key('orders-reload'),
                  onPressed: h.reloadDetail,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Tải lại đơn'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount(this.label, this.value, {this.bold = false});
  final String label;
  final int value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: bold ? 17 : null,
              fontWeight: bold ? FontWeight.w800 : null,
            ),
          ),
        ),
        Text(
          formatVnd(value),
          key: bold ? const Key('orders-amount') : null,
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: bold ? 20 : null,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
