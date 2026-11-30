import '../models/customer_receipt.dart';
import '../models/session_backend_bill.dart';
import '../models/table_model.dart';
import '../utils/display_formatters.dart';

/// Builds from verified Payments invoice proof, never an Ordering sum.
class SessionPaidInvoiceDocument {
  SessionPaidInvoiceDocument(
    SessionBackendBill bill, {
    String? cashierName,
    ReceiptStore store = const ReceiptStore(),
    TableModel? table,
    DateTime? printedAt,
  }) {
    if (!bill.paid || bill.payment!.reference.trim().isEmpty) {
      throw const FormatException('Chưa có hóa đơn đã thanh toán hợp lệ.');
    }
    final payment = bill.payment!;
    receipt = CustomerReceipt(
      paid: true,
      testOutput: bill.testProvider,
      store: store,
      printedAt: printedAt ?? DateTime.now(),
      amounts: bill.amounts,
      details: {
        'Mã hóa đơn': shortId(bill.id),
        'Bàn': '${bill.quote['tableCode']}',
        if (table?.activeSessionId == bill.sessionId &&
            table?.code == bill.quote['tableCode'])
          'Khu vực': table!.areaName ?? table.area.label,
        'Phiên': shortId(bill.sessionId),
        'Thu ngân': cashierName ?? 'Chưa xác minh tên',
      },
      lines: [
        for (final line in bill.lines)
          OrderItem(
            name: line.name,
            options: line.options,
            quantity: line.quantity,
            unitPrice: line.unitPrice,
            note: line.note,
            status: OrderItemStatus.waiting,
            statusKnown: false,
          ),
      ],
      paymentDetails: {
        'Phương thức': switch (payment.method) {
          'Cash' => 'Tiền mặt (Cash)',
          'Transfer' => 'Chuyển khoản',
          _ => 'QR Pay',
        },
        'Thời gian xác nhận': mainTime(payment.paidAt!),
        'Mã giao dịch': shortTxnRef(payment.reference),
        if (payment.method == 'Transfer' && payment.tendered != null)
          'Số tiền đã nhận': formatVnd(payment.tendered),
        if (payment.method == 'Cash' &&
            payment.tendered != null &&
            payment.change != null) ...{
          'Tiền khách đưa': formatVnd(payment.tendered),
          'Tiền thối': formatVnd(payment.change),
        },
      },
    );
  }
  late final CustomerReceipt receipt;
  String get html => receipt.html;
}
