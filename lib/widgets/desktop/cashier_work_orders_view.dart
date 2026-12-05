import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../desktop/desktop_orders_controller.dart';
import '../../models/main_operations.dart';
import 'desktop_state_views.dart';
import 'order_flow.dart';
import 'page_header.dart';
import 'takeaway_detail.dart';
import 'work_order_detail_panel.dart';
import 'work_orders_table.dart';
import 'work_orders_toolbar.dart';

/// Đơn hàng: the orders of the branch for the people working them. A card to search and narrow (state chips with their counts, the day),
/// then the orders as a table, seven to a page, newest first, and beside it (or instead of it in a narrow window) the open order: a table
/// order with its drinks and the way to its bill, a takeaway order with its payment and hand-over. [trailing] are the shift, refresh and
/// notification controls shown in the header. Reads only, except what the takeaway order's own buttons do.
class CashierWorkOrdersView extends StatelessWidget {
  const CashierWorkOrdersView({
    required this.controller,
    this.trailing,
    super.key,
  });
  final DesktopCashierController controller;
  final Widget? trailing;

  MainDiningTable? _tableOf(MainOrder order) =>
      controller.tables.where((t) => t.id == order.tableId).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final b = c.board;
    final source = b.source;
    final header = DesktopPageHeader(
      title: 'Đơn hàng',
      subtitle: 'Theo dõi và xử lý đơn tại chỗ, mang đi theo phiên làm việc',
      trailing: trailing,
    );
    if (source.loading && source.orders.isEmpty && source.error == null) {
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
    if (source.error != null && source.orders.isEmpty) {
      return Column(
        children: [
          header,
          Expanded(
            child: DesktopMessageView(
              icon: Icons.cloud_off_outlined,
              title: 'Chưa tải được đơn hàng',
              message: source.error,
              actionLabel: 'Thử lại',
              onAction: source.load,
            ),
          ),
        ],
      );
    }
    final size = DesktopSize.of(context);
    final compact = size == DesktopSize.compact;
    final selected = b.selected;
    final table = DesktopPanel(
      child: WorkOrdersTable(
        board: b,
        onSelect: c.selectWorkOrder,
        emptyText:
            source.search.trim().isEmpty &&
                b.filter.name == 'all' &&
                source.day == OrdersDay.all
            ? 'Chưa có đơn hàng.'
            : 'Không có đơn khớp.',
        header: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              const Text(
                'Danh sách đơn hàng',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const Key('takeaway-new'),
                    onPressed: () => startTakeawayFlow(context, c),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: const Text('Tạo đơn mang về'),
                  ),
                  // A takeaway order at the counter: the Backend has no type of its own, so the note says so; the name is optional.
                  OutlinedButton.icon(
                    key: const Key('takeaway-new-counter'),
                    onPressed: () =>
                        startTakeawayFlow(context, c, atCounter: true),
                    icon: const Icon(Icons.storefront_outlined),
                    label: const Text('Tạo đơn tại quầy'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    final Widget detailBody;
    if (selected == null) {
      detailBody = const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một đơn hàng',
        message: 'Món, tổng tiền và việc cần làm tiếp hiện ở đây.',
      );
    } else if (selected.type == 'Takeaway') {
      detailBody = TakeawayDetail(
        controller: c,
        onBack: compact ? () => c.selectWorkOrder(null) : null,
      );
    } else {
      final dining = _tableOf(selected);
      final open = !selected.isVoid;
      detailBody = WorkOrderDetailPanel(
        order: selected,
        onBack: compact ? () => c.selectWorkOrder(null) : null,
        onOpenBill: selected.tableId == null
            ? null
            : () {
                c.showSection(CashierSection.tables);
                c.selectTable(selected.tableId);
              },
        onAddItems: dining == null || !open
            ? null
            : () => startOrderFlow(context, c, dining),
      );
    }
    final detail = DesktopPanel(child: detailBody);
    final toolbar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (source.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: DesktopBanner(
              message: source.error!,
              isError: true,
              actionLabel: 'Thử lại',
              onAction: source.loading ? null : source.load,
            ),
          ),
        WorkOrdersToolbar(board: b),
        if (source.loading) const LinearProgressIndicator(),
      ],
    );
    final content = compact
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: selected != null ? detail : table,
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                  child: table,
                ),
              ),
              SizedBox(
                width: size == DesktopSize.wide ? 420 : 340,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
                  child: detail,
                ),
              ),
            ],
          );
    final top = [header, if (!compact || selected == null) toolbar];
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight < 560 * (scale < 1 ? 1.0 : scale)
          // A short window (or big text): the page scrolls instead of squeezing the table out.
          ? SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...top,
                  SizedBox(height: 520, child: content),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...top,
                Expanded(child: content),
              ],
            ),
    );
  }
}
