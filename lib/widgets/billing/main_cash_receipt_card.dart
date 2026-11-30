import 'package:flutter/material.dart';
import '../../utils/display_formatters.dart';
import '../../models/main_cash_payment.dart';
import '../../models/main_operations.dart';
import '../create_order/customization_options.dart';

class MainCashReceiptCard extends StatelessWidget {
  const MainCashReceiptCard({required this.receipt, super.key});
  final MainCashReceipt receipt;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Đã ghi nhận tiền mặt',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          Text(
            'Số tiền: ${formatOrderMoney(money(receipt.payment['amount']))}',
          ),
          Text('Khách đưa: ${formatOrderMoney(receipt.tendered)}'),
          Text('Trả lại: ${formatOrderMoney(receipt.change)}'),
          Text(
            'Mã giao dịch: ${shortTxnRef(receipt.payment['transactionRef'] as String?)}',
          ),
          const Text('Trạng thái đơn và phiên bàn được cập nhật riêng.'),
        ],
      ),
    ),
  );
}
