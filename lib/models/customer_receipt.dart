import 'dart:convert';
import 'session_bill_view.dart';
import 'table_model.dart';
import '../utils/display_formatters.dart';
import '../utils/qr_svg.dart';
import '../utils/vietqr_payload.dart';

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
    this.billTitle = false,
    String? bankQrPayload,
    this.qrExpiresAt,
    String? staticQrPayload,
    this.staticQrContent,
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
    // The pay-by-QR block is printed only for an unpaid slip and only for a bank QR that is valid for exactly this total.
    bankQr =
        !paid &&
            bankQrPayload != null &&
            isVietQrPayload(bankQrPayload, amount: amounts.total!)
        ? bankQrPayload
        : null;
    // One QR per slip: a live pay-now QR replaces the fixed one so the customer is never offered two.
    staticQr = !paid && bankQr == null && isStaticVietQrPayload(staticQrPayload)
        ? staticQrPayload
        : null;
  }
  late final String? bankQr;

  /// The fixed (no-amount) bank QR printed on an unpaid bill: the customer types the amount, the cashier confirms what arrived.
  late final String? staticQr;
  final String? staticQrContent;

  /// Printed under the QR so a customer knows until when it can be scanned.
  final DateTime? qrExpiresAt;
  String? get qrExpiryNote => bankQr == null || qrExpiresAt == null
      ? null
      : 'QR có hiệu lực đến ${hourMinute(qrExpiresAt!)}';
  final List<OrderItem> lines;
  final SessionBillAmounts amounts;
  final DateTime printedAt;
  final ReceiptStore store;
  final Map<String, String> details, paymentDetails;
  final bool paid, testOutput;

  /// The Windows counter prints every slip as a plain "BILL" (paid or not); the phone app keeps the long titles. An unpaid one then says so
  /// in the status stamp instead of in its title.
  final bool billTitle;
  String get title => billTitle
      ? 'BILL'
      : paid
      ? 'HÓA ĐƠN THANH TOÁN'
      : 'PHIẾU TẠM TÍNH – CHƯA THANH TOÁN';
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

  /// A paid slip says so: a "Trạng thái: ĐÃ THANH TOÁN" stamp, then the payment lines (method, time). An unpaid slip has none (a "BILL" one
  /// has "CHƯA THANH TOÁN").
  Map<String, String> get payment => paid
      ? {'Trạng thái': 'ĐÃ THANH TOÁN', ...paymentDetails}
      : billTitle
      ? const {'Trạng thái': 'CHƯA THANH TOÁN'}
      : const {};

  /// The same slip titled "BILL".
  CustomerReceipt asBill() => CustomerReceipt(
    lines: lines,
    amounts: amounts,
    printedAt: printedAt,
    details: details,
    store: store,
    paymentDetails: paymentDetails,
    paid: paid,
    testOutput: testOutput,
    bankQrPayload: bankQr,
    qrExpiresAt: qrExpiresAt,
    staticQrPayload: staticQr,
    staticQrContent: staticQrContent,
    billTitle: true,
  );

  String get html => toHtml();
  String toHtml({String? logoDataUri}) {
    if (logoDataUri != null &&
        !RegExp(
          r'^data:image/(jpeg|png);base64,[A-Za-z0-9+/=]+$',
        ).hasMatch(logoDataUri)) {
      throw const FormatException('Logo in phải là ảnh nhúng hợp lệ.');
    }
    String e(Object? value) => const HtmlEscape().convert('$value');
    String pair(String name, String value) =>
        '<div class="pair"><span class="k">${e(name)}</span><span class="v">${e(value)}</span></div>';
    final rows = [
      for (var i = 0; i < lines.length; i++)
        '<tr><td class="c">${i + 1}</td><td><strong>${e(lines[i].name)}</strong>'
            '${lines[i].options.isEmpty ? '' : '<div class="detail">${e(lines[i].options)}</div>'}'
            '${lines[i].note?.trim().isNotEmpty != true ? '' : '<div class="detail">Ghi chú: ${e(lines[i].note)}</div>'}'
            '</td><td class="c">${lines[i].quantity}</td><td>${e(formatVnd(lines[i].unitPrice))}</td><td>${e(formatVnd(lines[i].totalPrice))}</td></tr>',
    ].join();
    final status = payment['Trạng thái'];
    final paymentRows = payment.entries
        .where((v) => v.key != 'Trạng thái')
        .map((v) => pair(v.key, v.value))
        .join();
    final qr = bankQr;
    final fixedQr = staticQr;
    return '''<!doctype html><html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><meta name="aicos-paper-width" content="80mm"><title>AICOS K80</title>
<style>@page{margin:3mm}*{box-sizing:border-box}body{width:74mm;margin:0 auto;color:#000;background:#fff;font-family:sans-serif;font-size:11px;line-height:1.45;overflow-wrap:anywhere}
header,footer{text-align:center}h1{font-size:28px;letter-spacing:2px;margin:0}p{margin:2px 0}.logo{width:140px;height:114px;overflow:hidden;margin:auto}.logo img{width:224px;height:173px;max-width:none;transform:translate(-42px,-30px);filter:grayscale(1) brightness(.7) contrast(20)}
.sub{font-size:10px;letter-spacing:1px}.store{font-size:13px;margin-top:6px}.rule{border:0;border-top:3px double #000;margin:10px 0}.thin{border:0;border-top:1px dashed #555;margin:10px 0}
.banner{border:1.5px solid #000;padding:6px 4px;text-align:center;font-size:11.5px;font-weight:800;white-space:nowrap;margin:8px 0}.notice{font-weight:bold;text-align:center;margin:6px 0}
.pair{display:flex;justify-content:space-between;align-items:flex-start;gap:10px;margin:4px 0}.k{flex:0 0 38%;font-weight:600}.v{flex:1;text-align:right}
table{width:100%;table-layout:fixed;border-collapse:collapse;font-size:10px;margin-top:4px}th{border-top:1px solid #000;border-bottom:1px solid #000;padding:5px 2px;font-size:9.5px;text-align:right}td{padding:6px 2px;vertical-align:top;text-align:right;border-bottom:1px dotted #777;overflow-wrap:anywhere}
th:nth-child(1){width:8%;text-align:center}th:nth-child(2){width:36%;text-align:left}th:nth-child(3){width:8%;text-align:center}th:nth-child(4),th:nth-child(5){width:24%}td:nth-child(2){text-align:left}td.c{text-align:center}.detail{font-size:9px;margin-top:2px;white-space:pre-wrap;font-weight:400}tr{break-inside:avoid}
.totals{margin-top:8px}.totals .pair .k{font-weight:400}.grand{display:flex;justify-content:space-between;align-items:center;border:2px solid #000;padding:8px 10px;margin:10px 0 4px;font-size:17px;font-weight:800}
.stamp{width:62%;margin:10px auto 6px;border:2px solid #000;padding:5px;text-align:center;font-weight:800;letter-spacing:1px}
.qr{text-align:center;border:1.5px dashed #000;padding:8px;margin:12px 0 4px}.qr b{display:block;font-size:12px;letter-spacing:.5px;margin-bottom:6px}.qr svg{display:block;width:46mm;height:46mm;margin:0 auto}.qr small{display:block;font-size:9px;margin-top:6px}
footer{margin-top:12px}footer strong{font-size:12px}</style></head>
<body><header>${logoDataUri == null ? '<h1>AICOS</h1>' : '<div class="logo"><img src="$logoDataUri" alt="Logo AICOS"></div>'}<p class="sub">SMART COFFEE CHAIN</p>
${store.name == null ? '' : '<p class="store"><strong>${e(store.name)}</strong></p>'}${store.address == null ? '' : '<p>${e(store.address)}</p>'}${store.phone == null ? '' : '<p>Hotline: ${e(store.phone)}</p>'}</header>
<hr class="rule"><div class="banner">${e(title)}</div>${testOutput ? '<p class="notice">DỮ LIỆU KIỂM THỬ — KHÔNG THU TIỀN THẬT</p>' : ''}
${metadata.entries.map((v) => pair(v.key, v.value)).join()}<hr class="thin">
<table><thead><tr><th>STT</th><th>Tên món</th><th>SL</th><th>Đơn giá</th><th>Thành tiền</th></tr></thead><tbody>$rows</tbody></table>
<div class="totals">${totals.entries.map((v) => pair(v.key, formatVnd(v.value))).join()}</div>
<div class="grand"><span>Tổng thanh toán</span><span>${e(formatVnd(amounts.total))}</span></div>
${status == null ? '' : '<div class="stamp">${e(status)}</div>'}${paymentRows.isEmpty ? '' : '<div>$paymentRows</div>'}
${fixedQr == null ? '' : '<div class="qr fixed"><b>CHUYỂN KHOẢN NHANH</b>${qrSvg(fixedQr)}<small>Quét bằng ứng dụng ngân hàng · nhập số tiền ${e(formatVnd(amounts.total))}</small>${staticQrContent == null ? '' : '<small><strong>Nội dung: ${e(staticQrContent)}</strong></small>'}<small>Thu ngân xác nhận sau khi nhận đủ tiền</small></div>'}
${qr == null ? '' : '<div class="qr"><b>QUÉT MÃ ĐỂ THANH TOÁN</b>${qrSvg(qr)}<small>Quét bằng ứng dụng ngân hàng · ${e(formatVnd(amounts.total))}</small>${qrExpiryNote == null ? '' : '<small><strong>${e(qrExpiryNote)}</strong></small>'}</div>'}
<hr class="rule"><footer><strong>Cảm ơn quý khách!</strong><p>Hẹn gặp lại tại AICOS Coffee.</p></footer></body></html>''';
  }
}
