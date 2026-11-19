import 'package:flutter/material.dart';

import '../../models/customer_order.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_common.dart';

/// The bill after a successful payment. In the demo it is marked as simulated; with the Backend its fields come from the
/// payment transaction (reference, provider, amount, time) so it can also be mailed or printed like the staff K80 receipt.
class PaymentReceiptScreen extends StatelessWidget {
  const PaymentReceiptScreen({required this.receipt, super.key});

  final PaymentReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final order = receipt.order;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hóa đơn'),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Icon(Icons.check_circle, color: AppColors.tertiary, size: 64),
          const SizedBox(height: 8),
          const Text(
            'Thanh toán thành công',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            order.type == CustomerOrderType.takeaway
                ? 'Quán đã nhận đơn. Đến ${order.branchName} lúc ${customerTime(order.pickupAt!)} để lấy nhé.'
                : 'Quán đã nhận đơn, nước sẽ được mang ra bàn ${order.tableCode}.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
          if (receipt.simulated)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Hóa đơn giả lập của bản demo, chưa gửi lên Backend.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.onSecondaryContainer,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.surfaceContainerHighest),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  order.branchName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                Text(
                  'Đơn ${order.shortCode} · ${customerDate(receipt.paidAt)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const Divider(height: 24),
                for (final line in order.lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${line.quantity} × ${line.name}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (line.options.isNotEmpty)
                                Text(
                                  line.options.join(' · '),
                                  style: const TextStyle(
                                    color: AppColors.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(formatVnd(line.total)),
                      ],
                    ),
                  ),
                const Divider(height: 20),
                _row('Tạm tính', formatVnd(order.subtotal)),
                if (order.discount > 0)
                  _row(
                    'Giảm giá (${order.voucherCode})',
                    '-${formatVnd(order.discount)}',
                  ),
                _row('Đã thanh toán', formatVnd(receipt.amount), bold: true),
                const Divider(height: 20),
                _row('Hình thức', receipt.method.label),
                _row('Mã giao dịch', receipt.transactionRef),
                _row('Mã đơn', order.orderCode),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Về thực đơn'),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              fontSize: bold ? 17 : 14,
            ),
          ),
        ),
      ],
    ),
  );
}
