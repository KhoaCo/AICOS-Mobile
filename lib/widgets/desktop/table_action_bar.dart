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
import 'seating_dialog.dart';
import 'item_move_dialog.dart';
import 'order_move_dialog.dart';
import 'table_merge_dialog.dart';
import 'split_bill_dialog.dart';
import 'table_transfer_dialog.dart';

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
        // Moving, seating together and splitting the bill live in one menu, so the bar stays short.
        if (session != null)
          _TableTools(controller: c, table: table, hasBill: bill != null),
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

/// One button "Thao tác bàn" that opens what can be done with the table's session besides ordering and paying: move it to a free table,
/// seat it together with another, share its bill into payment groups. Each entry says in a line what it does, or why it is not available.
class _TableTools extends StatelessWidget {
  const _TableTools({
    required this.controller,
    required this.table,
    required this.hasBill,
  });
  final DesktopCashierController controller;
  final MainDiningTable table;
  final bool hasBill;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final blocked = c.transfer.blockedReason(table);
    final pending = c.transfer.pendingFor(table) != null;
    // Moving some orders needs at least two live orders, so that one stays.
    final moveBlocked = c.sessionOrders.where((o) => !o.isVoid).length < 2
        ? 'Cần ít nhất hai đơn để tách một đơn sang bàn khác'
        : null;
    return MenuAnchor(
      menuChildren: [
        if (table.canOrder)
          _ToolEntry(
            key: const Key('cashier-transfer'),
            icon: Icons.swap_horiz,
            title: pending ? 'Xác minh chuyển bàn' : 'Chuyển bàn',
            hint:
                blocked ??
                (pending
                    ? 'Đã gửi yêu cầu chuyển nhưng chưa xác nhận. Kiểm tra lại, không chuyển lần nữa.'
                    : 'Chuyển nguyên phiên sang một bàn trống'),
            onPressed: blocked != null
                ? null
                : () => showTableTransferDialog(context, c, table),
          ),
        if (table.canOrder)
          _ToolEntry(
            key: const Key('cashier-merge'),
            icon: Icons.merge_type,
            title: 'Gộp bàn',
            hint: 'Dồn bàn khác vào bàn này, chung một bill',
            onPressed: () => showTableMergeDialog(context, c, table),
          ),
        if (table.canOrder)
          _ToolEntry(
            key: const Key('cashier-move-orders'),
            icon: Icons.drive_file_move_outlined,
            title: 'Chuyển đơn sang bàn khác',
            hint:
                moveBlocked ??
                'Tách vài lượt gọi món sang bàn khác, bill riêng',
            onPressed: moveBlocked != null
                ? null
                : () => showOrderMoveDialog(context, c, table),
          ),
        if (table.canOrder)
          _ToolEntry(
            key: const Key('cashier-move-items'),
            icon: Icons.local_cafe_outlined,
            title: 'Tách món sang bàn khác',
            hint: 'Chọn từng ly đã giao, sang bàn khác có bill riêng',
            onPressed: () => showItemMoveDialog(context, c, table),
          ),
        if (table.canOrder)
          _ToolEntry(
            key: const Key('cashier-seating'),
            icon: Icons.table_restaurant_outlined,
            title: 'Ghép bàn',
            hint: 'Chỉ cho các bàn ngồi chung, mỗi bàn vẫn tính tiền riêng',
            onPressed: () => showSeatingDialog(context, c, table),
          ),
        if (hasBill)
          _ToolEntry(
            key: const Key('cashier-split'),
            icon: Icons.call_split,
            title: 'Tách bill',
            hint: 'Chia món vào các nhóm thanh toán',
            onPressed: () => showSplitBillDialog(context, c, table),
          ),
      ],
      builder: (context, menu, _) => OutlinedButton.icon(
        key: const Key('cashier-table-actions'),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        icon: const Icon(Icons.more_horiz),
        label: Text(pending ? 'Thao tác bàn · cần xác minh' : 'Thao tác bàn'),
      ),
    );
  }
}

class _ToolEntry extends StatelessWidget {
  const _ToolEntry({
    required this.icon,
    required this.title,
    required this.hint,
    required this.onPressed,
    super.key,
  });
  final IconData icon;
  final String title, hint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => MenuItemButton(
    onPressed: onPressed,
    leadingIcon: Icon(icon),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 240, maxWidth: 320),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(
              hint,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
