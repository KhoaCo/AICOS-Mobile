import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Where an order was taken, in words: the table, "Tại quầy" (a counter order) or "Mang về".
String ordersPlace(MainOrder order, {required bool counter}) =>
    order.type == 'Takeaway'
    ? (counter ? 'Tại quầy' : 'Mang về')
    : order.tableCode == null
    ? order.serviceLabel
    : 'Bàn ${order.tableCode}';

/// The chip of the state of an order's money: green when paid, lilac while waiting, amber when part is paid, grey when refunded, red when
/// the order did not go ahead (the word of its state: cancelled, customer did not come, could not be made).
(String, Color, Color) ordersPaymentChip(MainOrder o) {
  if (o.isVoid) {
    return (
      o.statusLabel,
      AppColors.errorContainer,
      AppColors.onErrorContainer,
    );
  }
  return switch (o.paymentStatus) {
    'Paid' => ('Đã thanh toán', AppColors.tertiaryFixed, AppColors.tertiary),
    'Unpaid' => (
      'Chờ thanh toán',
      const Color(0xFFE9E3FA),
      const Color(0xFF4B3A93),
    ),
    'PartiallyPaid' => (
      'Thanh toán một phần',
      const Color(0xFFFCE8C8),
      const Color(0xFF7A4A12),
    ),
    'Refunded' => (
      'Đã hoàn tiền',
      AppColors.surfaceContainerHigh,
      AppColors.onSurfaceVariant,
    ),
    _ => (
      'Chưa xác định',
      AppColors.surfaceContainerHigh,
      AppColors.onSurfaceVariant,
    ),
  };
}

/// What the "Thanh toán" column says: how it was paid, "Chưa thu" while unpaid, "Đã thu" when paid and the Backend does not say how. A
/// cancelled order says what became of its money: "Không thu tiền" when none came in, "Đã hoàn tiền" when it was given back, and the
/// money still held ("Đã thu · chưa hoàn") when it was paid and not refunded, so nobody has to guess.
String ordersMethod(MainOrder o) {
  if (o.isVoid) {
    return switch (o.paymentStatus) {
      'Unpaid' => 'Không thu tiền',
      'Refunded' => 'Đã hoàn tiền',
      'Paid' || 'PartiallyPaid' => 'Đã thu · chưa hoàn',
      _ => '—',
    };
  }
  if (o.paymentStatus == 'Unpaid') return 'Chưa thu';
  return o.methodLabel ?? (o.paymentStatus == 'Paid' ? 'Đã thu' : '—');
}

/// Below this width the table drops the payment and time columns (the time goes under the code).
const _wideTable = 620.0;
const _eyeWidth = 36.0;

/// The orders as a table: titles, one row per order (the chosen one tinted), a line with how many are shown and the button for older
/// orders. Every row has the same height; the rows scroll, the titles and the footer stay.
class OrdersTable extends StatelessWidget {
  const OrdersTable({
    required this.orders,
    required this.selectedId,
    required this.isCounter,
    required this.onSelect,
    required this.hasMore,
    required this.loadingMore,
    required this.onMore,
    required this.emptyText,
    super.key,
  });
  final List<MainOrder> orders;
  final String? selectedId;
  final bool Function(MainOrder) isCounter;
  final ValueChanged<String> onSelect;
  final bool hasMore, loadingMore;
  final VoidCallback onMore;
  final String emptyText;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= _wideTable;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              'Hóa đơn',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          _Titles(wide: wide),
          Expanded(
            child: orders.isEmpty
                ? Center(
                    child: Text(
                      emptyText,
                      key: const Key('orders-empty'),
                      style: const TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  )
                : Scrollbar(
                    child: ListView(
                      children: [
                        for (final o in orders)
                          _Row(
                            order: o,
                            counter: isCounter(o),
                            selected: o.id == selectedId,
                            wide: wide,
                            onTap: () => onSelect(o.id),
                          ),
                      ],
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Hiển thị ${orders.length} hóa đơn đã tải',
                    key: const Key('orders-count'),
                    style: const TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                ),
                if (hasMore)
                  OutlinedButton.icon(
                    key: const Key('orders-more'),
                    onPressed: loadingMore ? null : onMore,
                    icon: loadingMore
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.expand_more),
                    label: const Text('Tải thêm đơn cũ hơn'),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Column widths shared by the titles and the rows so they line up: code · where · method · time · total · state, then the eye.
List<int> _flexes(bool wide) =>
    wide ? const [3, 3, 3, 3, 3, 4] : const [4, 3, 4];

class _Titles extends StatelessWidget {
  const _Titles({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final f = _flexes(wide);
    Widget cell(int i, String text, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: f[i],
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
      key: const Key('orders-titles'),
      color: AppColors.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          cell(0, 'Mã HĐ'),
          cell(1, 'Bàn / Loại'),
          if (wide) ...[
            cell(2, 'Thanh toán'),
            cell(3, 'Thời gian'),
            cell(4, 'Tổng tiền', align: TextAlign.end),
            const SizedBox(width: 24),
            cell(5, 'Trạng thái'),
          ] else
            cell(2, 'Tổng tiền', align: TextAlign.end),
          const SizedBox(width: _eyeWidth),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.order,
    required this.counter,
    required this.selected,
    required this.wide,
    required this.onTap,
  });
  final MainOrder order;
  final bool counter, selected, wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final f = _flexes(wide);
    final (label, background, foreground) = ordersPaymentChip(o);
    final hourDate = mainTime(o.createdAt).split(' ');
    Widget text(String value, {FontWeight? weight, TextAlign? align}) => Text(
      value,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontWeight: weight),
    );
    final chip = Align(
      alignment: Alignment.centerLeft,
      child: DesktopChip(label, color: background, onColor: foreground),
    );
    return Material(
      color: selected ? AppColors.primaryFixed : Colors.transparent,
      child: InkWell(
        key: Key('orders-row-${o.code}'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.outlineVariant.withValues(alpha: .5),
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: f[0],
                child: wide
                    ? text(o.code, weight: FontWeight.w800)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          text(o.code, weight: FontWeight.w800),
                          Text(
                            mainTime(o.createdAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.outline,
                            ),
                          ),
                        ],
                      ),
              ),
              Expanded(
                flex: f[1],
                child: text(ordersPlace(o, counter: counter)),
              ),
              if (wide) ...[
                Expanded(flex: f[2], child: text(ordersMethod(o))),
                Expanded(
                  flex: f[3],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hourDate.last,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        hourDate.first,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.outline,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: f[4],
                  child: text(
                    formatVnd(o.amount),
                    weight: FontWeight.w700,
                    align: TextAlign.end,
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(flex: f[5], child: chip),
              ] else
                Expanded(
                  flex: f[2],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      text(
                        formatVnd(o.amount),
                        weight: FontWeight.w700,
                        align: TextAlign.end,
                      ),
                      const SizedBox(height: 2),
                      Align(alignment: Alignment.centerRight, child: chip),
                    ],
                  ),
                ),
              const SizedBox(
                width: _eyeWidth,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Icon(
                    Icons.visibility_outlined,
                    size: 18,
                    color: AppColors.outline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
