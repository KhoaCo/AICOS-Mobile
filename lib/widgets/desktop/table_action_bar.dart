import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/main_operations.dart';
import '../../models/session_backend_bill.dart';
import '../../theme/app_theme.dart';
import 'bar_buttons_theme.dart';
import 'bill_payment_section.dart';
import 'bill_summary.dart';
import 'order_flow.dart';
import 'receipt_preview_dialog.dart';
import 'open_session_discount.dart';
import 'session_orders_section.dart';

/// The buttons of a table, in the order a cashier works, one row per kind of job: order and discount; pay and look at the Bill; print
/// (K80 estimate or paid invoice) and close the session. Each button is shown only when it makes sense for the table; Print and Close are
/// always there once the table has a session, and are enabled by what the Backend says. A row shares its width between its buttons, and a
/// row too narrow for that (a smaller panel or larger text) puts them one under the other, so no label is cut.
class TableActionBar extends StatelessWidget {
  const TableActionBar({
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
    final session = this.session;
    final SessionBackendBill? bill = c.bill;
    final locked = session != null && c.sessionLocked;
    void print() => showReceiptPreview(
      context,
      load: () => c.loadReceipt(table),
      printer: c.receiptPrinter,
      files: c.receiptFiles,
    );
    final rows = <List<Widget>>[
      [
        if (table.canOrder)
          OutlinedButton.icon(
            key: const Key('cashier-start-order'),
            onPressed: locked ? null : () => startOrderFlow(context, c, table),
            icon: const Icon(Icons.add_shopping_cart),
            label: Text(session == null ? 'Tạo đơn' : 'Gọi thêm món'),
          ),
        if (session != null && bill != null && !bill.paid)
          OutlinedButton.icon(
            key: const Key('cashier-discount'),
            onPressed: locked
                ? null
                : () => openSessionDiscount(
                    context,
                    c,
                    sessionId: session.id,
                    tableCode: table.code,
                  ),
            icon: const Icon(Icons.sell_outlined),
            label: const Text('Áp dụng giảm giá'),
          ),
      ],
      [
        if (session != null && BillCollectButton.isShown(c, session, bill))
          BillCollectButton(controller: c, session: session, bill: bill),
        if (session != null && bill != null)
          OutlinedButton.icon(
            key: const Key('cashier-bill-detail'),
            onPressed: () => showBillDetailDialog(
              context,
              bill: bill,
              tableCode: table.code,
              orders: c.sessionOrders,
              onPrint: print,
            ),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Xem chi tiết Bill'),
          ),
      ],
      [
        // One button for the bill: the Backend gives the estimate while it is unpaid and the invoice once paid, and the preview says which.
        if (session != null && bill != null)
          OutlinedButton.icon(
            key: const Key('cashier-receipt'),
            onPressed: print,
            icon: const Icon(Icons.print_outlined),
            label: const Text('In bill'),
          ),
        if (session != null) CloseSessionButton(controller: c, table: table),
      ],
    ];
    return Theme(
      data: compactButtons(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (locked)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Phiên đang thu tiền hoặc đã thanh toán nên không gọi thêm món hay đổi giảm giá được. Thu xong hoặc đóng phiên để bàn mở lại.',
                key: Key('table-locked-note'),
                style: TextStyle(fontSize: 12, color: AppColors.outline),
              ),
            ),
          for (final row in rows)
            if (row.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ButtonRow(children: row),
              ),
        ],
      ),
    );
  }
}

/// Buttons of one row, side by side with equal widths while each keeps room for a short label, one under the other when it does not.
class _ButtonRow extends StatelessWidget {
  const _ButtonRow({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const gap = 8.0;
    final growth = MediaQuery.textScalerOf(context).scale(1);
    final room = 126 * (growth < 1 ? 1 : growth);
    return LayoutBuilder(
      builder: (context, box) {
        final each =
            (box.maxWidth - gap * (children.length - 1)) / children.length;
        if (each >= room) {
          return Row(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(child: child),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const SizedBox(height: gap),
              child,
            ],
          ],
        );
      },
    );
  }
}
