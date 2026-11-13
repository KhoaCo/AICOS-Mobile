import 'package:flutter/material.dart';

enum TableSessionTab { orders, served, history }

class TableSessionTabs extends StatelessWidget {
  const TableSessionTabs({
    required this.selected,
    required this.orderCount,
    required this.onChanged,
    super.key,
  });
  final TableSessionTab selected;
  final int orderCount;
  final ValueChanged<TableSessionTab> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedButton<TableSessionTab>(
    showSelectedIcon: false,
    style: const ButtonStyle(
      visualDensity: VisualDensity.compact,
      textStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ),
    segments: [
      ButtonSegment(
        value: TableSessionTab.orders,
        label: Text('Đơn hàng ($orderCount)'),
        icon: const Icon(Icons.receipt_long_outlined, size: 16),
      ),
      const ButtonSegment(
        value: TableSessionTab.served,
        label: Text('Đã phục vụ'),
        icon: Icon(Icons.task_alt, size: 16),
      ),
      const ButtonSegment(
        value: TableSessionTab.history,
        label: Text('Lịch sử'),
        icon: Icon(Icons.history, size: 16),
      ),
    ],
    selected: {selected},
    onSelectionChanged: (values) => onChanged(values.single),
  );
}
