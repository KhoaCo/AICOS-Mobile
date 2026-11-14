import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/session_backend_bill.dart';
import '../../models/table_model.dart';
import '../../services/session_paid_invoice_document.dart';
import '../../utils/display_formatters.dart';
import '../table_detail/order_item_tile.dart';

class SessionPaidInvoicePreview extends StatefulWidget {
  const SessionPaidInvoicePreview({
    required this.bill,
    this.cashierName,
    super.key,
  });
  final SessionBackendBill bill;
  final String? cashierName;
  @override
  State<SessionPaidInvoicePreview> createState() =>
      _SessionPaidInvoicePreviewState();
}

class _SessionPaidInvoicePreviewState extends State<SessionPaidInvoicePreview> {
  bool _copying = false;
  String? _message;
  Future<void> _copy() async {
    if (_copying) return;
    setState(() => _copying = true);
    try {
      await Clipboard.setData(
        ClipboardData(
          text: SessionPaidInvoiceDocument(
            widget.bill,
            cashierName: widget.cashierName,
          ).html,
        ),
      );
      if (mounted) {
        setState(() => _message = 'Đã sao chép hóa đơn HTML; chưa gửi máy in.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Chưa xuất được hóa đơn. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    if (!bill.paid) return const Text('Chưa xác minh được hóa đơn PAID.');
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Hóa đơn đã thanh toán',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            if (bill.testProvider)
              const Text('GIAO DỊCH KIỂM THỬ — không thu tiền thật'),
            SelectableText('Mã hóa đơn: ${bill.id}'),
            Text('Bàn: ${bill.quote['tableCode']}'),
            Text(
              'Phương thức: ${bill.payment!.method == 'Cash' ? 'Tiền mặt' : 'QR'}',
            ),
            Text('Thanh toán lúc: ${mainTime(bill.payment!.paidAt!)}'),
            SelectableText('Mã giao dịch: ${bill.payment!.reference}'),
            Text('Thu ngân: ${widget.cashierName ?? 'Chưa xác minh tên'}'),
            const SizedBox(height: 12),
            for (final line in bill.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OrderItemTile(
                  item: OrderItem(
                    name: line.name,
                    quantity: line.quantity,
                    unitPrice: line.unitPrice,
                    options: line.options,
                    note: line.note,
                    status: OrderItemStatus.waiting,
                    statusKnown: false,
                  ),
                  showStatus: false,
                ),
              ),
            Text(
              'Tổng thanh toán: ${formatVnd(bill.total)}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const Text(
              'Bản xem trước hóa đơn, chưa phải xác nhận đã in từ thiết bị.',
            ),
            OutlinedButton.icon(
              onPressed: _copying ? null : _copy,
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Sao chép bản in hóa đơn'),
            ),
            if (_message != null) Text(_message!),
          ],
        ),
      ),
    );
  }
}
