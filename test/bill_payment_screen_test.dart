import 'dart:async';
import 'package:aicos_mobile/screens/bill_payment_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/cash_collection_form.dart';
import 'package:aicos_mobile/widgets/billing/payment_method_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Cash rejects empty, insufficient and out-of-range tender', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: CashCollectionForm(
              amount: 165000,
              scopeLabel: 'Test',
              embedded: true,
              onConfirm: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    for (final amount in ['', '164999', '100000001', '100000000']) {
      await tester.enterText(find.byType(TextField), amount);
      await tester.pumpAndSettle();
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Xác nhận đã nhận đủ tiền'),
      );
      expect(button.onPressed != null, amount == '100000000');
    }
  });
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('Cash page $width waits for precheck and works with keyboard', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 850);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      final guard = Completer<bool>();
      PaymentSelection? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                child: const Text('Mở'),
                onPressed: () async {
                  result = await Navigator.push<PaymentSelection>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BillPaymentScreen(
                        amount: 165000,
                        title: 'Bàn 05',
                        reference: 'Phiên: session-test',
                        precheck: () => guard.future,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CashCollectionForm), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      guard.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(CashCollectionForm), findsOneWidget);
      expect(find.text('Thẻ ngân hàng'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, '170.000đ'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, '200.000đ'), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.enterText(find.byType(TextField), '200000');
      await tester.pumpAndSettle();
      expect(find.text('Tiền trả lại: 35.000đ'), findsOneWidget);
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      final confirm = find.text('Xác nhận đã nhận đủ tiền');
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(result?.cashReceived, 200000);
      expect(result?.method, PaymentMethod.cash);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('failed precheck never opens Cash; retry uses a fresh result', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BillPaymentScreen(
          amount: 165000,
          title: 'Đơn mang về',
          reference: 'OD-test',
          precheck: () async {
            calls++;
            if (calls == 1) throw TimeoutException('offline');
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CashCollectionForm), findsNothing);
    await tester.ensureVisible(find.text('Thử lại'));
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(CashCollectionForm), findsOneWidget);
  });

  testWidgets(
    'denied Cash remains blocked; QR selection does not run Cash guard',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BillPaymentScreen(
            amount: 165000,
            title: 'Bàn 05',
            reference: 'session-test',
            qrAvailable: true,
            precheck: () async {
              calls++;
              return false;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.byType(CashCollectionForm), findsNothing);
      await tester.tap(find.text('QR Pay'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Tạo giao dịch QR'), findsOneWidget);
      expect(find.byType(CashCollectionForm), findsNothing);
    },
  );

  testWidgets('Takeaway QR option is selectable and returns a QR choice', (
    tester,
  ) async {
    PaymentSelection? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              child: const Text('Mở'),
              onPressed: () async {
                result = await Navigator.push<PaymentSelection>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BillPaymentScreen(
                      amount: 32000,
                      title: 'Đơn mang về',
                      reference: 'ORD-1',
                      takeaway: true,
                      qrAvailable: true,
                      precheck: () async => true,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    expect(find.text('QR chưa được bật cho hóa đơn này'), findsNothing);
    await tester.tap(find.text('QR Pay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mở màn QR đơn mang về'));
    await tester.pumpAndSettle();
    expect(result?.method, PaymentMethod.qr);
  });
}
