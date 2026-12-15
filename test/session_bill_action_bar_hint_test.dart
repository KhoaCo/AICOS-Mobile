import 'package:aicos_mobile/widgets/billing/session_bill_action_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget bar({VoidCallback? onInvoice, bool paid = false}) => MaterialApp(
  home: Scaffold(
    bottomNavigationBar: SessionBillActionBar(
      onEstimatePreview: () {},
      onPay: () {},
      onInvoice: onInvoice,
      paid: paid,
    ),
  ),
);

void main() {
  const hint = 'In hóa đơn chỉ mở sau khi hệ thống xác nhận đã thanh toán.';
  testWidgets('a disabled invoice button says why', (tester) async {
    await tester.pumpWidget(bar());
    expect(find.textContaining(hint), findsOneWidget);
  });

  testWidgets('no hint once the invoice can be printed', (tester) async {
    await tester.pumpWidget(bar(onInvoice: () {}, paid: true));
    expect(find.textContaining(hint), findsNothing);
  });
}
