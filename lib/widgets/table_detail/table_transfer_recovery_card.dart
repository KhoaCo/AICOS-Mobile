import 'package:flutter/material.dart';
import '../../models/pending_table_transfer.dart';

class TableTransferRecoveryCard extends StatelessWidget {
  const TableTransferRecoveryCard({
    required this.pending,
    required this.busy,
    required this.onVerify,
    required this.onHistory,
    super.key,
  });

  final PendingTableTransfer pending;
  final bool busy;
  final VoidCallback onVerify, onHistory;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chuyển bàn ${pending.source.code} → ${pending.target.code}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            pending.operationId == null
                ? 'Chưa rõ hệ thống đã nhận yêu cầu. Xác minh yêu cầu cũ trước khi chọn bàn khác.'
                : 'Hệ thống đã lưu chuyển bàn; đang chờ Kitchen xác nhận đồng bộ.',
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy ? null : onVerify,
                icon: const Icon(Icons.sync),
                label: const Text('Xác minh chuyển bàn'),
              ),
              TextButton(
                onPressed: busy ? null : onHistory,
                child: const Text('Lịch sử chuyển'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
