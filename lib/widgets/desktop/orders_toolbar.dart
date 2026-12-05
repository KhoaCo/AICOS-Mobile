import 'package:flutter/material.dart';

import '../../desktop/desktop_orders_controller.dart';
import '../../theme/app_theme.dart';
import 'toolbar_card.dart';

/// Above the table, in one card: the search and the choices of the kind of order and the day, and the payment chips with how many orders each holds.
class OrdersToolbar extends StatelessWidget {
  const OrdersToolbar({required this.history, super.key});
  final DesktopOrdersController history;

  @override
  Widget build(BuildContext context) {
    final h = history;
    final scoped = h.scoped;
    Widget dropdown<T>({
      required Key key,
      required String label,
      required T value,
      required List<T> values,
      required String Function(T) text,
      required ValueChanged<T> onChanged,
    }) => SizedBox(
      width: 150,
      child: DropdownButtonFormField<T>(
        key: key,
        isExpanded: true,
        initialValue: value,
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final v in values)
            DropdownMenuItem(value: v, child: Text(text(v))),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    );
    return ToolbarCard(
      search: TextField(
        key: const Key('orders-search'),
        onChanged: h.setSearch,
        decoration: const InputDecoration(
          isDense: true,
          prefixIcon: Icon(Icons.search),
          hintText: 'Tìm mã đơn, bàn...',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        dropdown<OrdersFilter>(
          key: const Key('orders-type'),
          label: 'Loại đơn',
          value: h.filter,
          values: OrdersFilter.values,
          text: (f) => f.label,
          onChanged: h.setFilter,
        ),
        dropdown<OrdersDay>(
          key: const Key('orders-day'),
          label: 'Ngày',
          value: h.day,
          values: OrdersDay.values,
          text: (d) => d.label,
          onChanged: h.setDay,
        ),
      ],
      chips: [
        for (final p in OrdersPay.values)
          ChoiceChip(
            key: Key('orders-pay-${p.name}'),
            selected: h.pay == p,
            showCheckmark: false,
            selectedColor: AppColors.primaryContainer,
            backgroundColor: AppColors.surfaceContainerLowest,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: h.pay == p ? Colors.white : AppColors.onSurface,
            ),
            onSelected: (_) => h.setPay(p),
            label: Text('${p.label} (${scoped.where(p.matches).length})'),
          ),
      ],
    );
  }
}
