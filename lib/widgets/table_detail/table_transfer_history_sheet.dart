import 'package:flutter/material.dart';
import '../../models/main_operations.dart';

class TableTransferHistorySheet extends StatelessWidget {
  const TableTransferHistorySheet({
    required this.rows,
    required this.names,
    super.key,
  });
  final List<JsonObject> rows;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: .75,
    child: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Lịch sử chuyển bàn',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Chọn một lượt để kiểm tra đồng bộ hoặc xem bàn đích hiện tại.',
          ),
          for (final row in rows)
            ListTile(
              title: Text('${row['sourceCode']} → ${row['tableCode']}'),
              subtitle: Text(
                '${row['syncStatus'] == 'COMPLETED' ? 'Đã đồng bộ' : 'Đang chờ đồng bộ Kitchen'}\n${row['createdAtUtc']} · ${names[row['actorId']] ?? 'Chưa xác minh tên'}',
              ),
              trailing: Icon(
                row['syncStatus'] == 'COMPLETED'
                    ? Icons.chevron_right
                    : Icons.sync,
              ),
              onTap: () => Navigator.pop(context, row),
            ),
          if (rows.isEmpty) const Text('Chưa có lịch sử chuyển bàn.'),
        ],
      ),
    ),
  );
}
