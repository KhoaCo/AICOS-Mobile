import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../models/session_backend_bill.dart';
import 'bill_overview_totals.dart';
import 'bill_payment_section.dart';
import 'bill_summary.dart';
import 'open_session_discount.dart';
import 'order_group_card.dart';
import 'session_orders_section.dart';

/// "Tổng quan" of a table: what was ordered (cards with the state of each order), the payment state, the totals of the Bill and a note on the
/// payment and closing rules. Everything is what the Backend returned; the app adds nothing of its own.
class TableOverviewTab extends StatelessWidget {
  const TableOverviewTab({
    required this.controller,
    required this.table,
    required this.session,
    super.key,
  });
  final DesktopCashierController controller;
  final MainDiningTable table;
  final MainTableSession? session;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final bill = c.bill;
    final session = this.session;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.billLoading) const LinearProgressIndicator(),
        if (session != null && session.hasNoOrders)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Các đơn của phiên này đã hủy hết nên bàn được tính là trống và gọi món mới được. Hệ thống vẫn giữ phiên mở và chưa cho nhân viên đóng một phiên đã từng có đơn nhưng chưa thanh toán.',
              key: Key('table-empty-session'),
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ),
        if (c.billMessage != null)
          Text(
            c.billMessage!,
            key: const Key('table-bill-message'),
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
        if (bill != null) ...[
          BillFlags(bill: bill),
          for (final group in OrderGroupCard.group(bill.lines).entries)
            OrderGroupCard(
              code: group.key,
              lines: group.value,
              order: c.sessionOrders
                  .where((o) => o.code == group.key)
                  .firstOrNull,
            ),
          const SizedBox(height: 4),
          _TotalsAndNote(
            controller: c,
            table: table,
            bill: bill,
            session: session,
          ),
        ],
        if (session != null)
          BillPaymentStatus(controller: c, session: session, bill: bill),
        if (session != null && !c.billLoading)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('cashier-reload-bill'),
              onPressed: c.reloadBill,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Tải lại bill'),
            ),
          ),
        const SizedBox(height: 8),
        const Text(
          'Tách bill, chuyển bàn và phục vụ từng ly chưa có trên Windows (dùng điện thoại).',
          style: TextStyle(fontSize: 12, color: AppColors.outline),
        ),
      ],
    );
  }
}

/// The totals and the rules note: side by side when the panel is wide enough for both, one under the other otherwise (a narrower panel or
/// larger text).
class _TotalsAndNote extends StatelessWidget {
  const _TotalsAndNote({
    required this.controller,
    required this.table,
    required this.bill,
    required this.session,
  });
  final DesktopCashierController controller;
  final MainDiningTable table;
  final SessionBackendBill bill;
  final MainTableSession? session;

  @override
  Widget build(BuildContext context) {
    final growth = MediaQuery.textScalerOf(context).scale(1);
    final totals = _Box(
      key: const Key('table-bill-totals'),
      child: BillOverviewTotals(
        bill: bill,
        due: session?.due,
        // The same condition as the button of the action bar: only a bill still to be paid can be discounted.
        onDiscount: session == null || bill.paid || controller.sessionLocked
            ? null
            : () => openSessionDiscount(
                context,
                controller,
                sessionId: session!.id,
                tableCode: table.code,
              ),
      ),
    );
    final note = _Box(
      key: const Key('table-rules-note'),
      color: const Color(0xFFFBF1DD),
      borderColor: const Color(0xFFEBD9B4),
      child: _RulesNote(controller: controller),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= 440 * (growth < 1 ? 1 : growth)) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: totals),
              const SizedBox(width: 10),
              Expanded(child: note),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [totals, const SizedBox(height: 10), note],
        );
      },
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child, this.color, this.borderColor, super.key});
  final Widget child;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color ?? AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: borderColor ?? AppColors.outlineVariant),
    ),
    child: child,
  );
}

class _RulesNote extends StatelessWidget {
  const _RulesNote({required this.controller});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline, size: 16, color: AppColors.primary),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              '• Tiền chỉ được tính là đã thu khi hệ thống xác nhận; app không tự đánh dấu đã thanh toán.\n'
              '• Chỉ đóng phiên được khi bill đã thanh toán, hoặc khi mọi đơn đã được khách trả riêng và không còn gì để thu. Đóng phiên không thu tiền và không có nghĩa là bàn đã dọn.',
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      SessionCloseNote(controller: controller),
    ],
  );
}
