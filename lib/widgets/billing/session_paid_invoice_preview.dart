import 'package:flutter/material.dart';
import '../../models/customer_receipt.dart';
import '../../models/session_backend_bill.dart';
import '../../models/table_model.dart';
import '../../services/session_paid_invoice_document.dart';
import 'customer_receipt_preview.dart';

class SessionPaidInvoicePreview extends StatelessWidget {
  const SessionPaidInvoicePreview({
    required this.bill,
    this.cashierName,
    this.table,
    this.reloadBill,
    this.loadStore,
    super.key,
  });
  final SessionBackendBill bill;
  final String? cashierName;
  final TableModel? table;
  final Future<SessionBackendBill> Function()? reloadBill;
  final Future<ReceiptStore> Function()? loadStore;
  @override
  Widget build(BuildContext context) => CustomerReceiptPreview(
    loadReceipt: () async {
      final current = await reloadBill?.call() ?? bill;
      final store = await loadStore?.call() ?? const ReceiptStore();
      return SessionPaidInvoiceDocument(
        current,
        cashierName: cashierName,
        store: store,
        table: table,
      ).receipt;
    },
  );
}
