import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';

class CashierShiftSummary extends StatelessWidget {
  const CashierShiftSummary({
    required this.shift,
    required this.cashierName,
    super.key,
  });
  final JsonObject shift;
  final String cashierName;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${shift['code']} · ${shift['status'] == 'OPEN' ? 'Đang mở' : 'Đã kết ca'}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text('Thu ngân: $cashierName'),
          Text('Mở: ${_time(shift['openedAtUtc'])}'),
          if (shift['closedAtUtc'] != null)
            Text('Kết: ${_time(shift['closedAtUtc'])}'),
          for (final entry in {
            'openingCash': 'Tiền đầu ca',
            'cashCollected': 'Tiền mặt đã thu',
            'expectedCash': 'Tiền mặt dự kiến',
            'countedCash': 'Tiền kiểm đếm',
            'difference': 'Chênh lệch',
          }.entries)
            if (shift[entry.key] is num)
              Text(
                '${entry.value}: ${formatVnd((shift[entry.key] as num).toInt())}',
              ),
          Text('Giao dịch đã xác nhận: ${shift['transactions']}'),
          if (shift['reportingPending'] is num &&
              (shift['reportingPending'] as num) > 0)
            Text(
              'Đang chờ đồng bộ Reporting: ${shift['reportingPending']} giao dịch. Không thu lại tiền.',
            ),
          const Text(
            'QR được báo cáo riêng theo chi nhánh, chưa phân bổ vào ca. Không tính QR vào két tiền mặt.',
          ),
          if (shift['needsReconciliation'] == true)
            const Text(
              'Cần quản lý kiểm tra giao dịch hoặc quy tắc hoàn tiền. Không tự sửa ledger.',
            ),
          if (shift['closingNote'] case final String note)
            Text('Ghi chú kết ca: $note'),
        ],
      ),
    ),
  );
  static String _time(Object? value) =>
      DateTime.tryParse('$value')?.toLocal().toString().split('.').first ??
      'Chưa có';
}
