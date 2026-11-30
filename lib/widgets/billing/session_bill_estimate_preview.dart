import 'package:flutter/material.dart';
import '../../models/session_bill_view.dart';
import '../../models/table_model.dart';
import '../../services/session_estimate_document.dart';
import 'customer_receipt_preview.dart';

class SessionBillEstimatePreview extends StatelessWidget {
  const SessionBillEstimatePreview({
    required this.table,
    required this.lines,
    required this.amounts,
    required this.preparedAt,
    this.branchName,
    this.staffName,
    this.reloadDocument,
    this.onCreateQr,
    super.key,
  });
  final TableModel table;
  final List<SessionBillLine> lines;
  final SessionBillAmounts amounts;
  final DateTime preparedAt;
  final String? branchName, staffName;
  final Future<SessionEstimateDocument> Function()? reloadDocument;
  final Future<void> Function()? onCreateQr;
  @override
  Widget build(BuildContext context) => CustomerReceiptPreview(
    onCreateQr: onCreateQr,
    loadReceipt: () async =>
        (await reloadDocument?.call() ??
                SessionEstimateDocument(
                  table: table,
                  lines: lines,
                  amounts: amounts,
                  preparedAt: preparedAt,
                  branchName: branchName,
                  staffName: staffName,
                ))
            .receipt,
  );
}
