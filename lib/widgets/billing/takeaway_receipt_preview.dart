import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/takeaway_receipt_document.dart';
import '../../utils/display_formatters.dart';
import '../serving/main_order_item_card.dart';

class TakeawayReceiptPreview extends StatelessWidget {
  const TakeawayReceiptPreview({required this.document, super.key});
  final TakeawayReceiptDocument document;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          document.isPaid
              ? 'Hóa đơn đã thanh toán'
              : 'TẠM TÍNH – CHƯA THANH TOÁN',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text('Mang về · ${document.order.code}'),
        const Text(
          'Bản xem trước — chưa gửi máy in, không phát sinh thanh toán.',
        ),
        for (final item in document.order.items) MainOrderItemCard(item: item),
        if (document.order.discountAmount != null)
          Text('Giảm giá: ${formatVnd(document.order.discountAmount!)}'),
        Text('Tổng thanh toán: ${formatVnd(document.order.amount)}'),
        if (document.payment case final payment?) ...[
          Text(
            'Phương thức: ${payment['method'] == 'Cash' ? 'Tiền mặt' : payment['method']}',
          ),
          SelectableText('Mã giao dịch: ${payment['transactionRef']}'),
          Text('Thu ngân: ${payment['cashierName'] ?? 'Chưa xác minh tên'}'),
        ],
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: document.html));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Đã sao chép HTML, chưa gửi máy in.'),
                ),
              );
            }
          },
          icon: const Icon(Icons.copy),
          label: const Text('Sao chép bản in'),
        ),
      ],
    ),
  );
}
