import 'dart:convert';
import 'session_bill_view.dart';
import 'table_model.dart';
import '../utils/display_formatters.dart';

class ReceiptStore {
  const ReceiptStore({this.name, this.address, this.phone});
  final String? name, address, phone;
}

/// Print snapshot only, not a Bill, ledger or payment command.
class CustomerReceipt {
  CustomerReceipt({
    required List<OrderItem> lines,
    required this.amounts,
    required this.printedAt,
    required Map<String, String> details,
    this.store = const ReceiptStore(),
    Map<String, String> paymentDetails = const {},
    this.paid = false,
    this.testOutput = false,
  }) : lines = List.unmodifiable(lines),
       details = Map.unmodifiable(details),
       paymentDetails = Map.unmodifiable(paymentDetails) {
    if (lines.isEmpty ||
        amounts.total == null ||
        amounts.total! < 0 ||
        lines.any((item) => item.quantity <= 0 || item.unitPrice < 0)) {
      throw const FormatException('Chưa đủ dữ liệu hóa đơn để in.');
    }
    if (amounts.subtotal != null &&
        lines.fold(0, (sum, item) => sum + item.totalPrice) !=
            amounts.subtotal) {
      throw const FormatException('Chi tiết món không khớp tạm tính.');
    }
  }
  final List<OrderItem> lines;
  final SessionBillAmounts amounts;
  final DateTime printedAt;
  final ReceiptStore store;
  final Map<String, String> details, paymentDetails;
  final bool paid, testOutput;
  String get title =>
      paid ? 'HÓA ĐƠN THANH TOÁN' : 'PHIẾU TẠM TÍNH – CHƯA THANH TOÁN';
  Map<String, int?> get totals => {
    'Tạm tính': amounts.subtotal,
    if (amounts.discount != null) 'Giảm giá': amounts.discount,
    if (amounts.tax != null && amounts.tax! > 0) 'Thuế': amounts.tax,
    if (amounts.serviceFee != null && amounts.serviceFee! > 0)
      'Phí dịch vụ': amounts.serviceFee,
  };
  Map<String, String> get metadata => {
    'Ngày giờ in': mainTime(printedAt),
    ...details,
  };
  Map<String, String> get payment =>
      paid ? {'Trạng thái': 'ĐÃ THANH TOÁN', ...paymentDetails} : const {};

  String get html => toHtml();
  String toHtml({String? logoDataUri}) {
    if (logoDataUri != null &&
        !RegExp(
          r'^data:image/(jpeg|png);base64,[A-Za-z0-9+/=]+$',
        ).hasMatch(logoDataUri)) {
      throw const FormatException('Logo in phải là ảnh nhúng hợp lệ.');
    }
    String e(Object? value) => const HtmlEscape().convert('$value');
    String pair(String name, String value, {bool total = false}) =>
        '<div class="pair${total ? ' total' : ''}"><span>${e(name)}</span><span>${e(value)}</span></div>';
    final rows = [
      for (var i = 0; i < lines.length; i++)
        '<tr><td>${i + 1}</td><td><strong>${e(lines[i].name)}</strong>'
            '${lines[i].options.isEmpty ? '' : '<div class="detail">${e(lines[i].options)}</div>'}'
            '${lines[i].note?.trim().isNotEmpty != true ? '' : '<div class="detail">Ghi chú: ${e(lines[i].note)}</div>'}'
            '</td><td>${lines[i].quantity}</td><td>${e(formatVnd(lines[i].unitPrice))}</td><td>${e(formatVnd(lines[i].totalPrice))}</td></tr>',
    ].join();
    return '''<!doctype html><html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><meta name="aicos-paper-width" content="80mm"><title>AICOS K80</title>
<style>@page{margin:3mm}*{box-sizing:border-box}body{width:74mm;margin:0 auto;color:#000;background:#fff;font-family:sans-serif;font-size:11px;line-height:1.4;overflow-wrap:anywhere}
header,footer{text-align:center}h1{font-size:27px;margin:0}h2{font-size:14px;margin:12px 0;text-align:center}p{margin:3px 0}.logo{width:140px;height:114px;overflow:hidden;margin:auto}.logo img{width:224px;height:173px;max-width:none;transform:translate(-42px,-30px);filter:grayscale(1) brightness(.7) contrast(20)}
hr{border:0;border-top:1px dashed #333;margin:12px 0}table{width:100%;table-layout:fixed;border-collapse:collapse;font-size:10px}th,td{padding:6px 2px;vertical-align:top;text-align:right;overflow-wrap:anywhere}th{border-bottom:1px solid #555}th:nth-child(1){width:7%}th:nth-child(2){width:35%;text-align:left}td:nth-child(2){text-align:left}th:nth-child(3){width:8%}th:nth-child(4),th:nth-child(5){width:25%}.detail{font-size:9px;margin-top:3px;white-space:pre-wrap}
.pair{display:flex;justify-content:space-between;gap:8px;margin:5px 0}.pair span:last-child{text-align:right;max-width:65%}.total{font-size:16px;font-weight:bold;border-top:1px dashed #555;padding-top:8px}tr{break-inside:avoid}footer{margin-top:14px}.notice{font-weight:bold;text-align:center}</style></head>
<body><header>${logoDataUri == null ? '<h1>AICOS</h1>' : '<div class="logo"><img src="$logoDataUri" alt="Logo AICOS"></div>'}<p>Smart Coffee Chain</p>
${store.name == null ? '' : '<p><strong>${e(store.name)}</strong></p>'}${store.address == null ? '' : '<p>${e(store.address)}</p>'}${store.phone == null ? '' : '<p>Hotline: ${e(store.phone)}</p>'}</header>
<hr><h2>${e(title)}</h2>${testOutput ? '<p class="notice">DỮ LIỆU KIỂM THỬ — KHÔNG THU TIỀN THẬT</p>' : ''}
${metadata.entries.map((v) => pair(v.key, v.value)).join()}<hr>
<table><thead><tr><th>STT</th><th>Tên món</th><th>SL</th><th>Đơn giá</th><th>Thành tiền</th></tr></thead><tbody>$rows</tbody></table><hr>
${totals.entries.map((v) => pair(v.key, formatVnd(v.value))).join()}${pair('Tổng thanh toán', formatVnd(amounts.total), total: true)}
${payment.isEmpty ? '' : '<hr>${payment.entries.map((v) => pair(v.key, v.value)).join()}'}
<hr><footer><strong>Cảm ơn quý khách!</strong><p>Hẹn gặp lại tại AICOS Coffee.</p></footer></body></html>''';
  }
}
