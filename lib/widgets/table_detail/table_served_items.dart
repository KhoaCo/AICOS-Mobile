import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class TableServedItems extends StatelessWidget {
  const TableServedItems({required this.table, super.key});
  final TableModel table;

  @override
  Widget build(BuildContext context) {
    final served = [
      for (final order in table.orders.where((o) => !o.isCancelled))
        for (final item in order.items)
          if (item.statusKnown && item.status == OrderItemStatus.served)
            (order: order, item: item),
    ];
    if (served.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'Chưa có món được xác nhận đã phục vụ.',
          style: TextStyle(color: AppColors.onSurfaceVariant),
        ),
      );
    }
    return Column(
      children: [
        for (final row in served)
          Card(
            color: AppColors.surfaceContainerLowest,
            child: ListTile(
              leading: const Icon(Icons.task_alt, color: AppColors.tertiary),
              title: Text(
                '${row.item.name} ×${row.item.quantity}',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${row.order.code}\n${row.item.options}${row.item.note == null ? '' : '\n${row.item.note}'}',
                style: const TextStyle(fontSize: 11),
              ),
              isThreeLine: true,
            ),
          ),
      ],
    );
  }
}
