import 'dart:convert';
import 'dart:io';

import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_session_bill_repository.dart';
import 'package:aicos_mobile/repositories/main_table_detail_repository.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/screens/session_qr_payment_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/cash_collection_form.dart';
import 'package:aicos_mobile/widgets/billing/session_bill_action_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

void main() {
  final env = Platform.environment;
  testWidgets(
    'real QR UI creates one pending attempt and waits for signed provider proof',
    (tester) async {
      final url = Uri.parse(env['AICOS_BILL_STACK_URL']!);
      expect(url.scheme, 'http');
      expect(url.host, '127.0.0.1');
      expect(url.port, greaterThanOrEqualTo(32768));
      final marker = File(env['AICOS_QR_UI_READY']!);
      expect(
        marker.uri.pathSegments[marker.uri.pathSegments.length - 2],
        startsWith('aicos-bill-e2e-'),
      );
      expect(marker.uri.pathSegments.last, 'qr-ui-ready.json');
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      final transport = IOClient(HttpClient());
      HttpOverrides.global = overrides;
      final identity = MainIdentityRepository(
        MainBackendClient(baseUrl: url, client: transport),
      );
      late MainTableDetailRepository detail;
      late MainSessionBillRepository payments;
      await tester.runAsync(() async {
        await identity.login(
          env['AICOS_BILL_STACK_LOGIN']!,
          env['AICOS_BILL_STACK_PASSWORD']!,
          branchId: env['AICOS_BILL_STACK_BRANCH'],
        );
        final operations = MainOperationsRepository(identity);
        final table = await operations.table(
          env['AICOS_BILL_STACK_TABLE']!,
          env['AICOS_BILL_STACK_BRANCH']!,
        );
        detail = MainTableDetailRepository(operations, table);
        payments = MainSessionBillRepository(
          operations,
          env['AICOS_BILL_STACK_SESSION']!,
          table.branchId,
        );
        await detail.refresh();
        await payments.refresh();
      });
      addTearDown(() {
        detail.dispose();
        payments.dispose();
        transport.close();
      });
      expect(payments.bill!.qrAvailable, isTrue);
      expect(payments.bill!.payment, isNull);
      await tester.binding.setSurfaceSize(const Size(393, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> waitFor(bool Function() done) async {
        for (var i = 0; i < 600; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          // Post-frame prechecks and polling must open real sockets outside FakeAsync.
          await tester.runAsync(
            () => tester.pump(const Duration(milliseconds: 50)),
          );
          if (done()) {
            await tester.runAsync(() => tester.pump());
            return;
          }
        }
        fail('Real QR UI did not reach expected state; no success assumed.');
      }

      Future<void> tap(Finder target) async {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            target,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(target);
        await tester.runAsync(
          () => tester.pump(const Duration(milliseconds: 200)),
        );
        await tester.runAsync(() => tester.tap(target));
      }

      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: SessionBillDetailScreen(
              repository: detail,
              payments: payments,
              canManageBill: true,
            ),
          ),
        ),
      );
      await waitFor(() => !detail.isLoading && !payments.loading);
      await tap(find.text('Thanh toán QR'));
      await tap(
        find.descendant(
          of: find.byType(SessionBillActionBar),
          matching: find.text('Thanh toán'),
        ),
      );
      await waitFor(() => find.text('Tạo giao dịch QR').evaluate().isNotEmpty);
      expect(find.byType(CashCollectionForm), findsNothing);
      await tap(find.text('Tạo giao dịch QR'));
      await waitFor(
        () =>
            find.byType(SessionQrPaymentScreen).evaluate().isNotEmpty &&
            payments.bill?.pending == true &&
            !payments.loading,
      );
      expect(payments.bill!.paid, isFalse);
      expect(payments.bill!.testProvider, isTrue);
      expect(find.text('Đóng phiên bàn'), findsNothing);
      await tester.runAsync(
        () => marker.writeAsString(
          jsonEncode({
            'billId': payments.bill!.id,
            'transactionRef': payments.bill!.payment!.reference,
            'amount': payments.bill!.total,
          }),
        ),
      );
      // Only the external fixture holds the Mock webhook signing secret.
      await waitFor(
        () =>
            payments.bill?.paid == true &&
            !payments.loading &&
            !payments.sending,
      );
      expect(payments.bill!.payment!.method, 'QR');
      expect(payments.bill!.payment!.status, 'SUCCEEDED');
      expect(payments.closedConfirmed, isFalse);
      expect(
        find.text('Hệ thống đã xác minh thanh toán. Phiên bàn chưa tự đóng.'),
        findsOneWidget,
      );
      await tap(find.text('Quay lại hóa đơn'));
      await waitFor(
        () =>
            find.byType(SessionQrPaymentScreen).evaluate().isEmpty &&
            !payments.loading &&
            !detail.isLoading,
      );
      expect(payments.bill!.paid, isTrue);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => tester.pumpWidget(const SizedBox.shrink()));
    },
    skip:
        env['AICOS_QR_UI_TEST'] != 'true' ||
        env['AICOS_BILL_STACK_URL'] == null,
  );
}
