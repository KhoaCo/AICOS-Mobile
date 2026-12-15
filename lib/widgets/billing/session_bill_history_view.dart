import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';

class SessionBillHistoryView extends StatelessWidget {
  const SessionBillHistoryView({required this.history, super.key});
  final JsonObject history;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Lịch sử thanh toán phiên bàn',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        SelectableText('Bill: ${shortId(history['billId'] as String?)}'),
        for (final row in jsonObjects(history['attempts']))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${row['method'] == 'Cash' ? 'Tiền mặt' : 'QR'} · ${switch (row['status']) {
                'SUCCEEDED' => 'Thành công',
                'FAILED' => 'Thất bại',
                _ => 'Chờ xác minh',
              }}',
            ),
            subtitle: Text(
              '${row['transactionRef']}\nThu ngân: ${row['cashierName'] ?? 'Chưa xác minh tên'}${row['paidAtUtc'] == null ? '' : '\n${row['paidAtUtc']}'}',
            ),
            trailing: Text(formatVnd(money(row['amount']))),
          ),
        if (jsonObjects(history['attempts']).isEmpty)
          const Text('Chưa có giao dịch Bill được ghi nhận.'),
        if (history['hasMore'] == true)
          const Text('Đang hiển thị tối đa 100 giao dịch/sự kiện gần nhất.'),
        const Text(
          'Dữ liệu từ hệ thống; mở lịch sử không thu tiền hoặc phát hành bản in.',
        ),
      ],
    ),
  );
}
