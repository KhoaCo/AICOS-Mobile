import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

/// Facts from persisted timestamps, not a fabricated audit/event stream.
class TableSessionHistory extends StatelessWidget {
  const TableSessionHistory({required this.table, super.key});
  final TableModel table;

  @override
  Widget build(BuildContext context) {
    final entries = <({DateTime at, String text})>[
      if (table.startedAt case final at?) (at: at, text: 'Mở phiên bàn'),
      for (final order in table.orders) ...[
        if (order.createdAt case final at?)
          (at: at, text: 'Tạo đơn ${order.code}'),
        if (order.readyAt case final at?)
          (at: at, text: 'Hoàn thành pha chế ${order.code}'),
        if (order.deliveredAt case final at?)
          (at: at, text: 'Xác nhận phục vụ ${order.code}'),
      ],
    ]..sort((a, b) => b.at.compareTo(a.at));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Các mốc có thời gian được ghi nhận. Chưa có nhật ký thao tác đầy đủ của phiên.',
            style: TextStyle(fontSize: 11, color: AppColors.onSurfaceVariant),
          ),
        ),
        if (entries.isEmpty) const Text('Chưa có dữ liệu lịch sử phiên.'),
        for (final entry in entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history, color: AppColors.primary),
            title: Text(entry.text, style: const TextStyle(fontSize: 12)),
            subtitle: Text(
              '${entry.at.toLocal().day}/${entry.at.toLocal().month} · ${entry.at.toLocal().hour.toString().padLeft(2, '0')}:${entry.at.toLocal().minute.toString().padLeft(2, '0')}',
              style: const TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 11),
            ),
          ),
      ],
    );
  }
}
