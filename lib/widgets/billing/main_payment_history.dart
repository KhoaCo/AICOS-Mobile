import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../models/main_settlement.dart';
import '../create_order/customization_options.dart';
import '../../utils/display_formatters.dart';

class MainPaymentHistory extends StatelessWidget {
  const MainPaymentHistory({
    required this.payments,
    this.settlement,
    this.settlementError,
    super.key,
  });
  final List<JsonObject> payments;
  final MainSettlement? settlement;
  final String? settlementError;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (settlement case final snapshot?) ...[
        Text('Đối chiếu: ${snapshot.label}'),
        Text('Tiền nhận sau hoàn: ${formatOrderMoney(snapshot.netReceived)}'),
        const Text(
          'Kết quả tại thời điểm tra cứu, chưa phải xác nhận đóng bill.',
        ),
        const SizedBox(height: 8),
      ] else
        Text(settlementError ?? 'Chưa có kết quả đối soát từ Backend.'),
      const Text(
        'Giao dịch thanh toán',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      if (payments.isEmpty) const Text('Chưa có giao dịch được ghi nhận.'),
      for (final payment in payments)
        ListTile(
          title: Text(
            '${_status(payment['status'] as String)} · ${_method(payment['method'] as String)}',
          ),
          isThreeLine: false,
          contentPadding: EdgeInsets.zero,
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(payment['transactionRef'] as String),
              if (payment['createdAtUtc'] case final String value)
                Text('Tạo lúc: ${mainTime(DateTime.parse(value).toLocal())}'),
              if (payment['paidAtUtc'] case final String value)
                Text(
                  'Nhận tiền lúc: ${mainTime(DateTime.parse(value).toLocal())}',
                ),
              if (payment['cashierUserId'] case final String id)
                Text('Thu ngân (ID): $id'),
              if (payment['refundedAmount'] is num &&
                  money(payment['refundedAmount']) > 0)
                Text(
                  'Đã hoàn: ${formatOrderMoney(money(payment['refundedAmount']))}',
                ),
              if (payment['paidLate'] == true)
                const Text('Nhận tiền muộn — cần đối soát'),
            ],
          ),
          trailing: Text(formatOrderMoney(money(payment['amount']))),
        ),
      if (payments.length >= 50)
        const Text('Đang hiển thị tối đa 50 giao dịch gần nhất.'),
      const Text(
        'Trạng thái máy in: chưa kết nối. Không phát hành bill tự động.',
      ),
      const SizedBox(height: 8),
      const Wrap(
        spacing: 8,
        children: [
          OutlinedButton(onPressed: null, child: Text('Tiền mặt')),
          OutlinedButton(onPressed: null, child: Text('Thanh toán QR')),
        ],
      ),
      const Text(
        'Thanh toán đang chờ hoàn thiện kiểm thử chống thu trùng và '
        'xác nhận nhận tiền. Hiện chỉ xem trạng thái từ Backend.',
      ),
    ],
  );

  String _status(String status) => switch (status) {
    'Pending' => 'Chờ nhận tiền',
    'Succeeded' => 'Thành công',
    'Failed' => 'Thất bại',
    'Expired' => 'Hết hạn',
    'Cancelled' => 'Đã hủy',
    'PartiallyRefunded' => 'Hoàn một phần',
    'Refunded' => 'Đã hoàn tiền',
    _ => 'Chưa xác định',
  };
  String _method(String method) => switch (method) {
    'Cash' => 'Tiền mặt',
    'VietQR' => 'Chuyển khoản QR',
    _ => 'Phương thức khác',
  };
}
