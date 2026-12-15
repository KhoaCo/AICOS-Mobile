import '../models/customer_receipt.dart';
import '../models/main_operations.dart';
import '../models/main_settlement.dart';
import '../models/session_bill_view.dart';
import '../models/table_model.dart';
import '../utils/display_formatters.dart';

/// Customer preview from real Ordering lines and Payments proof; never calls receipt GET (which mutates print count).
class TakeawayReceiptDocument {
  TakeawayReceiptDocument(
    this.order,
    List<JsonObject> payments,
    MainSettlement? settlement, {
    required bool paid,
    ReceiptStore store = const ReceiptStore(),
    String? staffName,
    DateTime? printedAt,
    String? bankQrPayload,
    String? transferQrPayload,
    String? transferQrContent,
  }) {
    if (order.type != 'Takeaway' || order.items.isEmpty) {
      throw const FormatException('Chỉ xem phiếu của đơn mang về.');
    }
    var subtotal = 0;
    for (final item in order.items) {
      final quantity = item['quantity'];
      if (quantity is! int ||
          quantity <= 0 ||
          wholeVnd(item['totalPrice']) !=
              quantity * wholeVnd(item['unitPrice'])) {
        throw const FormatException('Chi tiết món chưa khớp số lượng/đơn giá.');
      }
      subtotal += wholeVnd(item['totalPrice']);
    }
    if (order.discountAmount == null && subtotal != order.amount ||
        order.originalAmount != null && subtotal != order.originalAmount ||
        order.discountAmount != null &&
            subtotal - order.discountAmount! != order.amount) {
      throw const FormatException('Tổng tiền chưa khớp chi tiết phiếu.');
    }
    final receipts = payments.where((p) => p['status'] == 'Succeeded').toList();
    if (!paid &&
        (order.paymentStatus != 'Unpaid' ||
            settlement?.state != 'AwaitingPayment' ||
            settlement?.orderId != order.id ||
            settlement?.branchId != order.branchId ||
            settlement?.netReceived != 0)) {
      throw const FormatException(
        'Chưa xác minh đơn chưa thanh toán để lập tạm tính.',
      );
    }
    if (paid) {
      if (order.paymentStatus != 'Paid' ||
          settlement?.state != 'Settled' ||
          settlement?.orderId != order.id ||
          settlement?.branchId != order.branchId ||
          settlement?.netReceived != order.amount ||
          receipts.length != 1) {
        throw const FormatException(
          'Chưa có bằng chứng thanh toán đã đối soát.',
        );
      }
      payment = receipts.single;
      if (payment!['orderId'] != order.id ||
          payment!['branchId'] != order.branchId ||
          payment!['amount'] != order.amount ||
          payment!['requiresReconciliation'] == true ||
          (payment!['refundedAmount'] as num? ?? 0) != 0 ||
          DateTime.tryParse('${payment!['paidAtUtc']}') == null ||
          (payment!['transactionRef'] as String? ?? '').trim().isEmpty) {
        throw const FormatException('Giao dịch không khớp phiếu mang về.');
      }
    }
    isPaid = paid;
    final tendered = payment?['amountTendered'] == null
        ? null
        : wholeVnd(payment!['amountTendered']);
    final change = payment?['change'] == null
        ? null
        : wholeVnd(payment!['change']);
    if (payment?['method'] == 'Cash' &&
        tendered != null &&
        change != null &&
        (tendered < order.amount || change != tendered - order.amount)) {
      throw const FormatException('Tiền khách đưa/tiền thối chưa khớp.');
    }
    receipt = CustomerReceipt(
      paid: paid,
      printedAt: printedAt ?? DateTime.now(),
      store: store,
      testOutput: payment?['method'] == 'Mock',
      bankQrPayload: bankQrPayload,
      staticQrPayload: transferQrPayload,
      staticQrContent: transferQrContent,
      amounts: SessionBillAmounts(
        subtotal: subtotal,
        discount: order.discountAmount,
        total: order.amount,
      ),
      lines: [
        for (final item in order.items)
          OrderItem(
            name: item['productName'] as String,
            quantity: item['quantity'] as int,
            unitPrice: wholeVnd(item['unitPrice']),
            options:
                item['optionsText'] as String? ??
                jsonObjects(
                  item['options'] ?? [],
                ).map((o) => '${o['groupName']}: ${o['name']}').join(' · '),
            note: item['note'] as String?,
            status: OrderItemStatus.waiting,
            statusKnown: false,
          ),
      ],
      details: {
        'Loại đơn': 'Mang về',
        'Mã đơn': order.code,
        if (!paid && staffName != null && staffName.trim().isNotEmpty)
          'Thu ngân': staffName.trim(),
        if (paid)
          'Mã giao dịch': shortTxnRef(payment!['transactionRef'] as String),
        if (paid)
          'Thu ngân': payment!['cashierName'] as String? ?? 'Chưa xác minh tên',
      },
      paymentDetails: paid
          ? {
              'Phương thức': switch (payment!['method']) {
                'Cash' => 'Tiền mặt (Cash)',
                'Transfer' => 'Chuyển khoản',
                'QR' => 'QR Pay',
                _ => '${payment!['method']} (theo hệ thống)',
              },
              'Thời gian xác nhận': mainTime(
                DateTime.parse('${payment!['paidAtUtc']}').toLocal(),
              ),
              if (payment!['method'] == 'Cash' &&
                  tendered != null &&
                  change != null) ...{
                'Tiền khách đưa': formatVnd(tendered),
                'Tiền thối': formatVnd(change),
              },
            }
          : const {},
    );
  }
  final MainOrder order;
  JsonObject? payment;
  late final bool isPaid;
  late final CustomerReceipt receipt;
  String get html => receipt.html;
}
