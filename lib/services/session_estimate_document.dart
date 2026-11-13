import 'dart:convert';

import '../models/session_bill_view.dart';
import '../models/table_model.dart';
import '../utils/display_formatters.dart';

/// Portable customer estimate, not a tax invoice or a printer acknowledgement.
/// Uses immutable display snapshots; never recalculates the official total.
class SessionEstimateDocument {
  SessionEstimateDocument({
    required TableModel table,
    required List<SessionBillLine> lines,
    required SessionBillAmounts amounts,
    required DateTime preparedAt,
    String? branchName,
    String? staffName,
  }) : html = _render(table, lines, amounts, preparedAt, branchName, staffName);

  final String html;

  static String _render(
    TableModel table,
    List<SessionBillLine> lines,
    SessionBillAmounts amounts,
    DateTime preparedAt,
    String? branch,
    String? staff,
  ) {
    if (lines.isEmpty || amounts.total == null || amounts.total! < 0) {
      throw const FormatException('Chưa đủ dữ liệu lập bản tạm tính.');
    }
    const escape = HtmlEscape();
    String text(String value) => escape.convert(value);
    final rows = lines.map((line) {
      final item = line.item;
      if (item.quantity <= 0 || item.unitPrice < 0 || item.totalPrice < 0) {
        throw const FormatException('Số lượng hoặc giá món không hợp lệ.');
      }
      final options = item.options.isEmpty
          ? ''
          : '<div class="detail">${text(item.options)}</div>';
      final note = item.note?.trim();
      final notes = note == null || note.isEmpty
          ? ''
          : '<div class="detail">Ghi chú: ${text(note)}</div>';
      return '<tr><td>${text(item.name)}$options$notes</td>'
          '<td class="number">${item.quantity}</td>'
          '<td class="number">${text(formatVnd(item.unitPrice))}</td>'
          '<td class="number">${text(formatVnd(item.totalPrice))}</td></tr>';
    }).join();
    final totals =
        {
              'Tạm tính': amounts.subtotal,
              'Giảm giá': amounts.discount,
              'Thuế': amounts.tax,
              'Phí dịch vụ': amounts.serviceFee,
              'Tổng thanh toán': amounts.total,
            }.entries
            .map(
              (entry) =>
                  '<tr><td colspan="3">${text(entry.key)}</td>'
                  '<td class="number">${text(formatVnd(entry.value))}</td></tr>',
            )
            .join();
    return '''<!doctype html>
<html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>AICOS – Tạm tính</title>
<style>
@page { margin: 10mm; }
* { box-sizing: border-box; }
body { font-family: sans-serif; color: #000; margin: 0; }
header { text-align: center; }
h1 { font-size: 20px; } h2 { font-size: 14px; }
p { overflow-wrap: anywhere; font-size: 12px; }
table { width: 100%; border-collapse: collapse; table-layout: fixed; font-size: 11px; }
th,td { padding: 7px 3px; border-bottom: 1px solid #bbb; vertical-align: top; overflow-wrap: anywhere; }
th:first-child { width: 46%; text-align: left; }
.number { text-align: right; }
.detail { font-size: 10px; margin-top: 4px; }
tfoot { font-weight: bold; } tr { break-inside: avoid; }
</style></head><body>
<header><h1>AICOS Coffee</h1>
${branch == null ? '' : '<p>${text(branch)}</p>'}
<h2>TẠM TÍNH – CHƯA XÁC MINH THANH TOÁN</h2>
<p>Bản tạm tính chưa có mã hóa đơn được xác minh.</p></header>
<p>Bàn: ${text(table.code)} · ${text(table.areaName ?? table.area.label)}</p>
${table.activeSessionId == null ? '' : '<p>Phiên: ${text(table.activeSessionId!)}</p>'}
<p>Lập lúc: ${text(mainTime(preparedAt))}</p>
${staff == null ? '' : '<p>Người lập: ${text(staff)}</p>'}
<table><thead><tr><th>Món / Tùy chỉnh</th><th>Số lượng</th>
<th>Đơn giá</th><th>Thành tiền</th></tr></thead>
<tbody>$rows</tbody><tfoot>$totals</tfoot></table>
<p style="text-align:center">Cảm ơn quý khách!</p>
</body></html>''';
  }
}
