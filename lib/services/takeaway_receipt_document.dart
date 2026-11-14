import 'dart:convert';

import '../models/main_operations.dart';
import '../models/main_settlement.dart';
import '../utils/display_formatters.dart';

/// Customer preview from real Ordering lines and Payments proof; never calls receipt GET (which mutates print count).
class TakeawayReceiptDocument {
  TakeawayReceiptDocument(
    this.order,
    List<JsonObject> payments,
    MainSettlement? settlement, {
    required bool paid,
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
          DateTime.tryParse('${payment!['paidAtUtc']}') == null) {
        throw const FormatException('Giao dịch không khớp phiếu mang về.');
      }
    }
    isPaid = paid;
    String e(Object? value) => const HtmlEscape().convert('$value');
    final rows = order.items
        .map(
          (item) =>
              '<tr><td>${e(item['productName'])}<br>${e(jsonObjects(item['options'] ?? []).map((o) => '${o['groupName']}: ${o['name']}').join(' · '))}<br>${e(item['note'] ?? '')}</td><td>${e(item['quantity'])}</td><td>${e(formatVnd(money(item['unitPrice'])))}</td><td>${e(formatVnd(money(item['totalPrice'])))}</td></tr>',
        )
        .join();
    html =
        '<!doctype html><html lang="vi"><meta charset="utf-8"><style>body{font-family:sans-serif}table{width:100%;border-collapse:collapse}td,th{padding:6px;border-bottom:1px solid #ddd;overflow-wrap:anywhere}td:first-child{width:45%}</style>'
        '<h2>AICOS Coffee</h2><h3>${paid ? 'ĐÃ THANH TOÁN' : 'TẠM TÍNH – CHƯA THANH TOÁN'}</h3>'
        '<p>Mang về · ${e(order.code)}</p><table><tr><th>Món / Tùy chỉnh</th><th>SL</th><th>Đơn giá</th><th>Thành tiền</th></tr>$rows</table>'
        '<p>Tạm tính: ${e(formatVnd(subtotal))}</p>${order.discountAmount == null ? '' : '<p>Giảm giá: ${e(formatVnd(order.discountAmount!))}</p>'}'
        '<p>Tổng thanh toán: ${e(formatVnd(order.amount))}</p>'
        '${paid ? '<p>Phương thức: ${e(payment!['method'])}</p><p>Thanh toán lúc: ${e(payment!['paidAtUtc'])}</p><p>Mã giao dịch: ${e(payment!['transactionRef'])}</p>' : ''}'
        '<p>Cảm ơn quý khách!</p></html>';
  }
  final MainOrder order;
  JsonObject? payment;
  late final bool isPaid;
  late final String html;
}
