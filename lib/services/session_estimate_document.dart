import '../models/customer_receipt.dart';
import '../models/session_bill_view.dart';
import '../models/table_model.dart';
import '../utils/display_formatters.dart';

/// Customer estimate only; no payment or print-status mutation.
class SessionEstimateDocument {
  SessionEstimateDocument({
    required TableModel table,
    required List<SessionBillLine> lines,
    required SessionBillAmounts amounts,
    required DateTime preparedAt,
    String? branchName,
    String? staffName,
    ReceiptStore? store,
    bool demo = false,
    String? bankQrPayload,
    DateTime? bankQrExpiresAt,
    String? transferQrPayload,
    String? transferQrContent,
  }) : receipt = CustomerReceipt(
         lines: lines.map((line) => line.item).toList(),
         amounts: amounts,
         printedAt: preparedAt,
         store: store ?? ReceiptStore(name: branchName),
         testOutput: demo,
         bankQrPayload: bankQrPayload,
         qrExpiresAt: bankQrExpiresAt,
         staticQrPayload: transferQrPayload,
         staticQrContent: transferQrContent,
         details: {
           'Bàn': table.code,
           'Khu vực': table.areaName ?? table.area.label,
           if (table.activeSessionId != null)
             'Phiên': shortId(table.activeSessionId),
           'Người lập': ?staffName,
         },
       );
  final CustomerReceipt receipt;
  String get html => receipt.html;
}
