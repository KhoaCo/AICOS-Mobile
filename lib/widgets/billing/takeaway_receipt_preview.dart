import 'package:flutter/material.dart';
import '../../services/takeaway_receipt_document.dart';
import 'customer_receipt_preview.dart';

class TakeawayReceiptPreview extends StatelessWidget {
  const TakeawayReceiptPreview({
    required this.document,
    this.reloadDocument,
    super.key,
  });
  final TakeawayReceiptDocument document;
  final Future<TakeawayReceiptDocument> Function()? reloadDocument;
  @override
  Widget build(BuildContext context) => CustomerReceiptPreview(
    loadReceipt: () async => (await reloadDocument?.call() ?? document).receipt,
  );
}
