import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../desktop/desktop_orders_controller.dart';
import '../../models/main_operations.dart';
import 'desktop_state_views.dart';
import 'order_detail_panel.dart';
import 'orders_table.dart';
import 'orders_toolbar.dart';
import 'receipt_preview_dialog.dart';
import 'page_header.dart';

/// All orders of the branch (Hóa đơn): the page header, a toolbar (search, payment chips, kind and day), a table of the orders and, beside
/// it (or instead of it in a narrow window), the chosen order with its items, amounts, payment and transactions as the Backend reports
/// them. Reads only. [trailing] are the shift, refresh and notification controls shown in the header.
class CashierOrdersView extends StatelessWidget {
  const CashierOrdersView({required this.controller, this.trailing, super.key});
  final DesktopCashierController controller;
  final Widget? trailing;

  /// Opens the order where it lives: the table of a table order, the takeaway list for a takeaway order.
  void _openOriginal(MainOrder order) {
    if (order.type == 'Takeaway') {
      controller.showSection(CashierSection.takeaway);
      controller.selectWorkOrder(order.id, takeaway: true);
    } else {
      controller.showSection(CashierSection.tables);
      controller.selectTable(order.tableId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = controller.history;
    final header = DesktopPageHeader(
      title: 'Hóa đơn',
      subtitle: 'Tra cứu, xem chi tiết và in hóa đơn tại chi nhánh',
      trailing: trailing,
    );
    if (h.loading && h.orders.isEmpty && h.error == null) {
      return Column(
        children: [
          header,
          const Expanded(
            child: DesktopMessageView(
              icon: Icons.hourglass_empty,
              title: 'Đang tải đơn hàng…',
              busy: true,
            ),
          ),
        ],
      );
    }
    if (h.error != null && h.orders.isEmpty) {
      return Column(
        children: [
          header,
          Expanded(
            child: DesktopMessageView(
              icon: Icons.cloud_off_outlined,
              title: 'Chưa tải được đơn hàng',
              message: h.error,
              actionLabel: 'Thử lại',
              onAction: h.load,
            ),
          ),
        ],
      );
    }
    final size = DesktopSize.of(context);
    final table = DesktopPanel(
      child: OrdersTable(
        orders: h.shown,
        selectedId: h.selectedId,
        isCounter: h.isCounter,
        onSelect: h.select,
        hasMore: h.hasMore,
        loadingMore: h.loadingMore,
        onMore: h.loadMore,
        emptyText: h.search.trim().isEmpty && h.pay == OrdersPay.all
            ? 'Chưa có đơn hàng.'
            : 'Không có đơn nào khớp trong các đơn đã tải.',
      ),
    );
    final detail = DesktopPanel(
      child: OrderDetailPanel(
        history: h,
        onOpenOriginal: _openOriginal,
        onPrint: (order) => showReceiptPreview(
          context,
          load: () => h.loadReceipt(order),
          printer: controller.receiptPrinter,
          files: controller.receiptFiles,
        ),
        onBack: size == DesktopSize.compact ? () => h.select(null) : null,
      ),
    );
    final toolbar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (h.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: DesktopBanner(
              message: h.error!,
              isError: true,
              actionLabel: 'Thử lại',
              onAction: h.loading ? null : h.load,
            ),
          ),
        OrdersToolbar(history: h),
      ],
    );
    Widget body(double detailWidth) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
            child: table,
          ),
        ),
        SizedBox(
          width: detailWidth,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
            child: detail,
          ),
        ),
      ],
    );
    final compact = size == DesktopSize.compact;
    final content = compact
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: h.selectedId != null ? detail : table,
          )
        : body(size == DesktopSize.wide ? 420 : 340);
    final top = [header, if (!compact || h.selectedId == null) toolbar];
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight < 560
          // A short window: the page scrolls instead of squeezing the table out.
          ? ListView(
              children: [
                ...top,
                SizedBox(height: 420, child: content),
              ],
            )
          : Column(
              children: [
                ...top,
                Expanded(child: content),
              ],
            ),
    );
  }
}
