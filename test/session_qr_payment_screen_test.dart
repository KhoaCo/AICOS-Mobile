import 'package:aicos_mobile/screens/session_qr_payment_screen.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/screens/bill_payment_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/session_bill_action_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'session_bill_backend_integration_test.dart'
    show SessionBillApi, backendBill;
import 'session_bill_detail_screen_test.dart' show BillSource, billTable;

Map<String, dynamic> qrBill({bool paid = false}) {
  final data = backendBill(
    status: paid ? 'PAID' : 'UNPAID',
    paymentStatus: paid ? 'SUCCEEDED' : 'PENDING',
  );
  data['providerIsTest'] = true;
  (data['payment'] as Map)['method'] = 'QR';
  return data;
}

void main() {
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('QR $width polls without creating payment or closing session', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = SessionBillApi()..current = qrBill();
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SessionQrPaymentScreen(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('QR KIỂM THỬ'), findsOneWidget);
      expect(find.text('Chờ xác nhận thanh toán'), findsWidgets);
      expect(find.text('Đóng phiên bàn'), findsNothing);
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(repo.bill!.paid, isFalse);
      expect(api.commands, isEmpty);
      api.current = qrBill(paid: true);
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(repo.bill!.paid, isTrue);
      expect(
        find.text('Hệ thống đã xác minh thanh toán. Phiên bàn chưa tự đóng.'),
        findsOneWidget,
      );
      expect(repo.closedConfirmed, isFalse);
      expect(api.commands, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('offline hides stale proof and read retry recovers pending QR', (
    tester,
  ) async {
    final api = SessionBillApi()..current = qrBill();
    final repo = await api.billRepository();
    addTearDown(repo.dispose);
    await tester.pumpWidget(
      MaterialApp(home: SessionQrPaymentScreen(repository: repo)),
    );
    await tester.pumpAndSettle();
    api.billStatus = 503;
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(repo.bill, isNull);
    expect(
      find.text('Hệ thống đã xác minh thanh toán. Phiên bàn chưa tự đóng.'),
      findsNothing,
    );
    api.billStatus = 200;
    await tester.ensureVisible(find.text('Kiểm tra trạng thái'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiểm tra trạng thái'));
    await tester.pumpAndSettle();
    expect(repo.bill!.pending, isTrue);
    expect(api.commands, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'QR creation opens status page; reopening never creates another QR',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = SessionBillApi();
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SessionBillDetailScreen(
            repository: source,
            payments: repo,
            canManageBill: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SessionBillActionBar),
          matching: find.text('Thanh toán'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BillPaymentScreen), findsOneWidget);
      await tester.ensureVisible(find.text('QR Pay'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QR Pay'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Tạo giao dịch QR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tạo giao dịch QR'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionQrPaymentScreen), findsOneWidget);
      expect(repo.bill!.pending, isTrue);
      expect(api.commands, hasLength(1));
      expect(api.commands.single.path, endsWith('/payments/qr'));
      await tester.ensureVisible(find.text('Quay lại hóa đơn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quay lại hóa đơn'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Xem giao dịch QR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xem giao dịch QR'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionQrPaymentScreen), findsOneWidget);
      expect(api.commands, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
