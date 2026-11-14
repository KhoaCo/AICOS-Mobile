import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';

class SplitGroupCard extends StatelessWidget {
  const SplitGroupCard({
    required this.group,
    required this.lines,
    required this.dirty,
    this.onItems,
    this.onRename,
    this.onDelete,
    super.key,
  });
  final JsonObject group;
  final List<JsonObject> lines;
  final bool dirty;
  final VoidCallback? onItems, onRename, onDelete;
  @override
  Widget build(BuildContext context) {
    final slots = jsonObjects(group['items']);
    final subtotal = slots.fold<int>(
      0,
      (sum, slot) =>
          sum +
          (slot['quantity'] as int) *
              wholeVnd(
                lines.singleWhere(
                  (l) => l['orderItemId'] == slot['orderItemId'],
                )['unitPrice'],
              ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              group['name'] as String,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final slot in slots)
              Text(
                '${lines.singleWhere((l) => l['orderItemId'] == slot['orderItemId'])['name']} × ${slot['quantity']}',
              ),
            Text(
              '${dirty ? 'Dự kiến chưa lưu' : 'Tạm tính món'}: ${formatVnd(subtotal)}',
            ),
            const Text(
              'Số tiền phải trả của nhóm: chưa xác định chính sách phân bổ.',
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton(onPressed: onItems, child: const Text('Chọn món')),
                TextButton(onPressed: onRename, child: const Text('Đổi tên')),
                TextButton(onPressed: onDelete, child: const Text('Xóa nhóm')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
