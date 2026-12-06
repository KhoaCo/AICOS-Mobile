import 'package:flutter/material.dart';

import '../../desktop/desktop_work_board_controller.dart';
import '../../desktop/work_orders.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'orders_table.dart' show ordersPlace;
import 'table_pager.dart';

/// The chip of a [WorkStatus]: grey while it waits, amber at the bar, blue to serve, lilac to pay, green when done, red when cancelled.
Widget workStatusChip(WorkStatus status, {Key? key}) {
  final (Color back, Color text) = switch (status) {
    WorkStatus.waiting => (
      AppColors.surfaceContainerHigh,
      AppColors.onSurfaceVariant,
    ),
    WorkStatus.brewing => (const Color(0xFFFCE8C8), const Color(0xFF7A4A12)),
    WorkStatus.serving => (const Color(0xFFDDE8FA), const Color(0xFF1F4E8C)),
    WorkStatus.unpaid => (const Color(0xFFE9E3FA), const Color(0xFF4B3A93)),
    WorkStatus.done => (AppColors.tertiaryFixed, AppColors.tertiary),
    WorkStatus.cancelled => (
      AppColors.errorContainer,
      AppColors.onErrorContainer,
    ),
  };
  return DesktopChip(status.label, key: key, color: back, onColor: text);
}

/// How many drinks an order has: the quantities of its lines.
int orderItemCount(MainOrder o) => o.items.fold<int>(
  0,
  (sum, item) =>
      sum + (item['quantity'] is num ? (item['quantity'] as num).toInt() : 1),
);

/// The time of an order: hours and minutes for today, with the day before it for an earlier one.
String orderWhen(DateTime t, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final today = t.year == n.year && t.month == n.month && t.day == n.day;
  return today
      ? hourMinute(t)
      : '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')} ${hourMinute(t)}';
}

const _wideTable = 620.0;
const _eyeWidth = 48.0;

/// The orders of the page on screen as a table: code · table or kind · drinks · time · amount · state · view, the open one tinted, with
/// how many there are and the page buttons at the foot. [header] is the title row above the columns.
class WorkOrdersTable extends StatelessWidget {
  const WorkOrdersTable({
    required this.board,
    required this.header,
    required this.emptyText,
    required this.onSelect,
    super.key,
  });
  final DesktopWorkBoardController board;
  final Widget header;
  final String emptyText;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final b = board;
    final all = b.rows;
    final rows = b.pageRows;
    final current = b.page.clamp(0, b.pageCount - 1);
    final first = current * DesktopWorkBoardController.pageSize;
    final source = b.source;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= _wideTable;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            _Titles(wide: wide),
            Expanded(
              child: all.isEmpty
                  ? Center(
                      child: Text(
                        emptyText,
                        key: const Key('takeaway-empty'),
                        style: const TextStyle(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Scrollbar(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final order in rows)
                              _Row(
                                order: order,
                                counter: source.isCounter(order),
                                wide: wide,
                                selected: order.id == b.selectedId,
                                onTap: () => onSelect(order.id),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          all.isEmpty
                              ? 'Hiển thị 0 đơn hàng'
                              : 'Hiển thị ${first + 1}–${first + rows.length} / ${all.length} đơn hàng',
                          key: const Key('work-showing'),
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        // The Backend sends 30 orders at a time: older ones are one tap away.
                        if (source.hasMore)
                          TextButton(
                            key: const Key('work-more'),
                            onPressed: source.loadingMore
                                ? null
                                : source.loadMore,
                            child: Text(
                              source.loadingMore
                                  ? 'Đang tải…'
                                  : 'Tải thêm đơn cũ',
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (b.pageCount > 1)
                    TablePager(
                      keyPrefix: 'work',
                      current: current,
                      pageCount: b.pageCount,
                      onPage: b.setPage,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

const _flexes = [3, 6, 3, 3, 3, 4];

/// The room between the amount and the state, so the two never touch.
const _amountGap = 24.0;

class _Titles extends StatelessWidget {
  const _Titles({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    Widget cell(int flex, String text, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: flex,
          child: Text(
            text,
            textAlign: align,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        );
    return Container(
      key: const Key('work-titles'),
      color: AppColors.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: wide
            ? [
                cell(_flexes[0], 'Mã đơn'),
                cell(_flexes[1], 'Bàn / Loại'),
                cell(_flexes[2], 'Số món'),
                cell(_flexes[3], 'Thời gian'),
                cell(_flexes[4], 'Tổng tiền', align: TextAlign.end),
                const SizedBox(width: _amountGap),
                cell(_flexes[5], 'Trạng thái'),
                const SizedBox(width: _eyeWidth),
              ]
            : [
                cell(4, 'Mã đơn · giờ'),
                cell(4, 'Bàn / Trạng thái'),
                cell(3, 'Tổng tiền', align: TextAlign.end),
              ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.order,
    required this.counter,
    required this.wide,
    required this.selected,
    required this.onTap,
  });
  final MainOrder order;
  final bool counter, wide;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget text(String value, {FontWeight? weight, TextAlign? align}) => Text(
      value,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontWeight: weight),
    );
    final place = order.type == 'Takeaway'
        ? ordersPlace(order, counter: counter)
        : '${ordersPlace(order, counter: counter)} • Tại chỗ';
    final status = WorkStatus.of(order);
    final amount = text(
      formatVnd(order.amount),
      weight: FontWeight.w800,
      align: TextAlign.end,
    );
    return Material(
      color: selected ? AppColors.primaryFixed : Colors.transparent,
      child: InkWell(
        key: Key('takeaway-row-${order.code}'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.outlineVariant.withValues(alpha: .5),
              ),
            ),
          ),
          child: Row(
            children: wide
                ? [
                    Expanded(
                      flex: _flexes[0],
                      child: text(order.code, weight: FontWeight.w700),
                    ),
                    Expanded(flex: _flexes[1], child: text(place)),
                    Expanded(
                      flex: _flexes[2],
                      child: text('${orderItemCount(order)} món'),
                    ),
                    Expanded(
                      flex: _flexes[3],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          text(orderWhen(order.createdAt)),
                          if (order.pickupSlotStart != null)
                            Text(
                              key: Key('work-pickup-${order.code}'),
                              'Hẹn ${orderWhen(order.pickupSlotStart!)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.outline,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(flex: _flexes[4], child: amount),
                    const SizedBox(width: _amountGap),
                    Expanded(
                      flex: _flexes[5],
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: workStatusChip(status),
                      ),
                    ),
                    SizedBox(
                      width: _eyeWidth,
                      child: IconButton(
                        key: Key('work-view-${order.code}'),
                        tooltip: 'Xem chi tiết',
                        onPressed: onTap,
                        icon: const Icon(Icons.visibility_outlined, size: 20),
                      ),
                    ),
                  ]
                : [
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          text(order.code, weight: FontWeight.w700),
                          Text(
                            '${orderWhen(order.createdAt)} · ${orderItemCount(order)} món${order.pickupSlotStart == null ? '' : ' · hẹn ${orderWhen(order.pickupSlotStart!)}'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          text(place),
                          const SizedBox(height: 2),
                          workStatusChip(status),
                        ],
                      ),
                    ),
                    Expanded(flex: 3, child: amount),
                  ],
          ),
        ),
      ),
    );
  }
}
