import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../models/main_settlement.dart';
import '../../models/main_cash_payment.dart';
import 'main_cash_receipt_card.dart';
import '../create_order/customization_options.dart';
import '../../utils/display_formatters.dart';

class MainPaymentHistory extends StatelessWidget {
  const MainPaymentHistory({
    required this.payments,
    this.settlement,
    this.settlementError,
    this.onCash,
    this.cashPending = false,
    this.cashReceipt,
    this.showActions = true,
    super.key,
  });
  final List<JsonObject> payments;
  final MainSettlement? settlement;
  final String? settlementError;
  final VoidCallback? onCash;
  final bool cashPending;
  final MainCashReceipt? cashReceipt;
  final bool showActions;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (cashReceipt case final receipt?)
        MainCashReceiptCard(receipt: receipt),
      if (cashPending)
        const Text(
          'Chưa xác minh được xác nhận tiền mặt trước. '
          'Không thu lại tiền. Tải lại hoặc kiểm tra cùng xác nhận cũ.',
        ),
      if (settlement case final snapshot?) ...[
        Text('Đối chiếu: ${snapshot.label}'),
        Text('Tiền nhận sau hoàn: ${formatOrderMoney(snapshot.netReceived)}'),
        const Text(
          'Kết quả tại thời điểm tra cứu, chưa phải xác nhận đóng bill.',
        ),
        const SizedBox(height: 8),
      ] else
        Text(settlementError ?? 'Chưa có kết quả đối soát từ hệ thống.'),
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
              if (payment['amountTendered'] case final num amount)
                Text('Khách đưa: ${formatOrderMoney(money(amount))}'),
              if (payment['change'] case final num amount)
                Text('Tiền thừa: ${formatOrderMoney(money(amount))}'),
              if (payment['createdAtUtc'] case final String value)
                Text('Tạo lúc: ${mainTime(DateTime.parse(value).toLocal())}'),
              if (payment['paidAtUtc'] case final String value)
                Text(
                  'Nhận tiền lúc: ${mainTime(DateTime.parse(value).toLocal())}',
                ),
              if (payment['cashierUserId'] != null)
                Text(
                  'Thu ngân: ${payment['cashierName'] ?? 'Chưa xác minh tên'}',
                ),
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
      if (showActions) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: onCash,
              child: Text(
                cashPending ? 'Kiểm tra xác nhận tiền mặt' : 'Tiền mặt',
              ),
            ),
            const OutlinedButton(onPressed: null, child: Text('Thanh toán QR')),
          ],
        ),
        const Text(
          'Thu ngân hoặc quản lý xác nhận tiền mặt sau khi nhận đủ tiền. '
          'Thanh toán QR chưa được mở.',
        ),
      ],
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
