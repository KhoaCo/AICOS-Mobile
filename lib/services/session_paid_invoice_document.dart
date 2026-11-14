import 'dart:convert';

import '../models/session_backend_bill.dart';
import '../utils/display_formatters.dart';

/// Builds only from the verified Payments invoice endpoint, never an Ordering sum.
class SessionPaidInvoiceDocument {
  SessionPaidInvoiceDocument(SessionBackendBill bill, {String? cashierName}) {
    if (!bill.paid) {
      throw const FormatException('Chưa có hóa đơn đã thanh toán hợp lệ.');
    }
    String text(String value) => const HtmlEscape().convert(value);
    final rows = bill.lines
        .map(
          (line) =>
              '<tr><td>${text(line.name)}'
              '<div>${text(line.options)}</div>'
              '${line.note == null ? '' : '<div>${text(line.note!)}</div>'}</td>'
              '<td>${line.quantity}</td><td>${text(formatVnd(line.unitPrice))}</td>'
              '<td>${text(formatVnd(line.total))}</td></tr>',
        )
        .join();
    final method = bill.payment!.method == 'Cash' ? 'Tiền mặt' : 'QR';
    html =
        '''<!doctype html><html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>AICOS – Hóa đơn đã thanh toán</title>
<style>@page{margin:10mm}body{font-family:sans-serif}table{width:100%;border-collapse:collapse;table-layout:fixed;font-size:11px}
td,th{padding:7px 3px;border-bottom:1px solid #bbb;text-align:right;overflow-wrap:anywhere;vertical-align:top}
td:first-child,th:first-child{width:46%;text-align:left}p{overflow-wrap:anywhere}tr{break-inside:avoid}</style>
</head><body><h2>AICOS Coffee</h2><h3>HÓA ĐƠN ĐÃ THANH TOÁN</h3>
${bill.testProvider ? '<p>GIAO DỊCH KIỂM THỬ — KHÔNG CÓ GIÁ TRỊ THU TIỀN THẬT</p>' : ''}
<p>Mã hóa đơn: ${text(bill.id)}</p><p>Phiên: ${text(bill.sessionId)}</p>
<p>Bàn: ${text(bill.quote['tableCode'] as String)}</p>
<table><thead><tr><th>Món / Tùy chỉnh</th><th>Số lượng</th><th>Đơn giá</th><th>Thành tiền</th></tr></thead><tbody>$rows</tbody></table>
<p>Tạm tính: ${text(formatVnd(bill.subtotal))}</p><p>Giảm giá: ${text(formatVnd(bill.discount))}</p>
<p>Thuế: ${text(formatVnd(bill.tax))}</p><p>Phí dịch vụ: ${text(formatVnd(bill.serviceFee))}</p>
<p>Tổng thanh toán: ${text(formatVnd(bill.total))}</p>
<p>Phương thức: $method</p><p>Thanh toán lúc: ${text(mainTime(bill.payment!.paidAt!))}</p>
<p>Mã giao dịch: ${text(bill.payment!.reference)}</p><p>Thu ngân: ${text(cashierName ?? 'Chưa xác minh tên')}</p><p>Cảm ơn quý khách!</p></body></html>''';
  }
  late final String html;
}
