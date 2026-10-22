import 'package:flutter/material.dart';

import '../../models/table_operation.dart';
import '../../theme/app_theme.dart';

class TableOperationHistorySheet extends StatelessWidget {
  const TableOperationHistorySheet({
    required this.tableCode,
    required this.records,
    super.key,
  });

  final String tableCode;
  final List<TableOperationRecord> records;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lịch sử bàn $tableCode',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Lịch sử mock trong phiên ứng dụng hiện tại.',
              style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 10),
            ),
            const SizedBox(height: 12),
            if (records.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text('Chưa có thao tác nào được ghi nhận.'),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: records.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, index) {
                    final record = records[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: _statusColor(
                          record.status,
                        ).withValues(alpha: .12),
                        child: Icon(
                          _icon(record.type),
                          color: _statusColor(record.status),
                          size: 19,
                        ),
                      ),
                      title: Text(
                        record.summary,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${record.actorName} (${record.actorCode}) · ${_time(record.createdAt)}',
                        style: const TextStyle(fontSize: 9),
                      ),
                      trailing: Text(
                        record.status.label,
                        style: TextStyle(
                          color: _statusColor(record.status),
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  static IconData _icon(TableOperationType type) => switch (type) {
    TableOperationType.move => Icons.swap_horiz,
    TableOperationType.merge => Icons.call_merge,
    TableOperationType.splitBill => Icons.call_split,
    TableOperationType.adjustBill => Icons.edit_document,
    TableOperationType.endSession => Icons.stop_circle_outlined,
  };

  static Color _statusColor(TableOperationStatus status) => switch (status) {
    TableOperationStatus.completed => AppColors.tertiary,
    TableOperationStatus.draft => AppColors.secondary,
    TableOperationStatus.pendingApproval => AppColors.error,
  };

  static String _time(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute · ${value.day}/${value.month}/${value.year}';
  }
}
