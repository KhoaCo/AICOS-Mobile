import 'package:flutter/material.dart';
import 'cash_collection_form.dart';

class SessionBillCashDialog extends StatelessWidget {
  const SessionBillCashDialog({required this.amount, this.billCode, super.key});
  final int amount;
  final String? billCode;
  @override
  Widget build(BuildContext context) => CashCollectionForm(
    amount: amount,
    billCode: billCode,
    scopeLabel:
        'Xác nhận đã nhận đủ tiền cho toàn bộ hóa đơn phiên bàn. Không tự đóng phiên.',
  );
}
