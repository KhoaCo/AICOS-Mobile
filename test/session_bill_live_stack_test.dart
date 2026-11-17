import 'dart:io';

import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_cashier_shift_repository.dart';
import 'package:aicos_mobile/widgets/billing/cashier_shift_summary.dart';
import 'package:aicos_mobile/widgets/billing/session_bill_action_bar.dart';
import 'package:aicos_mobile/widgets/billing/cash_collection_form.dart';
import 'package:aicos_mobile/widgets/billing/cashier_shift_money_form.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_session_bill_repository.dart';
import 'package:aicos_mobile/repositories/main_table_detail_repository.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

void main() {
  final env = Platform.environment;
  testWidgets(
    'real Cash UI confirms tender change and records one Bill payment',
    (tester) async {
      final url = Uri.parse(env['AICOS_BILL_STACK_URL']!);
      expect(url.host, '127.0.0.1');
      expect(url.port, isNot(anyOf(8080, 8081, 5101)));
      final saved = HttpOverrides.current;
      HttpOverrides.global = null;
      final transport = IOClient(HttpClient());
      HttpOverrides.global = saved;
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
      expect(payments.bill!.paid, false);
      expect(payments.bill!.total, 35000);
      await tester.binding.setSurfaceSize(const Size(393, 1000));
      Future<void> drain({bool paid = false}) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 100; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            if (!detail.isLoading &&
                !payments.loading &&
                !payments.sending &&
                (!paid || payments.bill?.paid == true)) {
              break;
            }
          }
        });
        await tester.runAsync(tester.pump);
      }

      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: SessionBillDetailScreen(
              repository: detail,
              payments: payments,
              canManageBill: true,
              staffName: identity.user!.fullName,
            ),
          ),
        ),
      );
      await drain();
      final action = find.descendant(
        of: find.byType(SessionBillActionBar),
        matching: find.text('Thanh toán'),
      );
      await tester.runAsync(() => tester.tap(action));
      if (env['AICOS_OPEN_SHIFT_FIRST'] == 'true') {
        Future<void> waitFor(bool Function() done) async {
          for (var i = 0; i < 150; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)),
            );
            await tester.runAsync(
              () => tester.pump(const Duration(milliseconds: 50)),
            );
            if (done()) return;
          }
          fail('Precheck route did not finish; Cash not assumed allowed.');
        }

        await waitFor(() => find.text('Mở ca thu ngân').evaluate().isNotEmpty);
        expect(find.byType(CashCollectionForm), findsNothing);
        await tester.runAsync(() => tester.tap(find.text('Mở ca thu ngân')));
        await waitFor(
          () =>
              find.text('Mở ca').evaluate().isNotEmpty &&
              find.byType(LinearProgressIndicator).evaluate().isEmpty,
        );
        await tester.runAsync(() => tester.tap(find.text('Mở ca')));
        await waitFor(
          () => find.byType(CashierShiftMoneyForm).evaluate().isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 350));
        await tester.enterText(find.byType(TextField).first, '100000');
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();
        await tester.runAsync(() => tester.tap(find.text('XÁC NHẬN MỞ CA')));
        await waitFor(
          () =>
              find.byType(CashierShiftMoneyForm).evaluate().isEmpty &&
              find.byType(LinearProgressIndicator).evaluate().isEmpty,
        );
        final shifts = (await tester.runAsync(
          () => MainCashierShiftRepository(
            identity,
            env['AICOS_BILL_STACK_BRANCH']!,
          ).shifts(status: 'OPEN'),
        ))!;
        expect(shifts, hasLength(1));
        expect(shifts.single['version'], 1);
        await tester.runAsync(tester.pageBack);
        await waitFor(
          () => find.byType(CashCollectionForm).evaluate().isNotEmpty,
        );
      }
      for (var i = 0; i < 150; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.runAsync(
          () => tester.pump(const Duration(milliseconds: 50)),
        );
        if (find.byType(CashCollectionForm).evaluate().isNotEmpty) break;
      }
      expect(find.byType(CashCollectionForm), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.enterText(find.byType(TextField), '50000');
      await tester.pump();
      expect(find.textContaining('15.000'), findsWidgets);
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.ensureVisible(find.text('Xác nhận đã nhận đủ tiền'));
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(find.text('Xác nhận đã nhận đủ tiền'));
        await tester.pump();
      });
      await drain(paid: true);
      await tester.pump(const Duration(milliseconds: 500));
      expect(payments.error, isNull);
      expect(payments.bill!.paid, true);
      await tester.runAsync(() async {
        final raw = await identity.request(
          'GET',
          '/api/v1/payments/bills/${payments.bill!.id}/invoice',
        );
        expect((raw as Map)['payment']['change'], 15000);
      });
      expect(find.textContaining('Đã thanh toán'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => tester.pumpWidget(const SizedBox.shrink()));
      await tester.binding.setSurfaceSize(null);
    },
    skip: env['AICOS_CASH_UI'] != 'true',
  );
  testWidgets(
    'real Gateway money shift and receipt render without attendance',
    (tester) async {
      final url = Uri.parse(env['AICOS_BILL_STACK_URL']!);
      expect(url.host, '127.0.0.1');
      expect(url.port, isNot(anyOf(8080, 8081, 5101)));
      final saved = HttpOverrides.current;
      HttpOverrides.global = null;
      final transport = IOClient(HttpClient());
      HttpOverrides.global = saved;
      addTearDown(transport.close);
      final identity = MainIdentityRepository(
        MainBackendClient(baseUrl: url, client: transport),
      );
      final repo = MainCashierShiftRepository(
        identity,
        env['AICOS_BILL_STACK_BRANCH']!,
      );
      await tester.runAsync(() async {
        await identity.login(
          env['AICOS_BILL_STACK_LOGIN']!,
          env['AICOS_BILL_STACK_PASSWORD']!,
          branchId: env['AICOS_BILL_STACK_BRANCH'],
        );
        try {
          final rows = await repo.shifts(status: 'OPEN');
          final own = rows.singleWhere(
            (s) => s['cashierId'] == identity.user!.id,
          );
          expect(own['cashCollected'], 105000);
          expect(own['expectedCash'], 205000);
          expect(own['qrCollected'], isNull);
          final transactions = await repo.transactions(own['id'] as String);
          expect(transactions, hasLength(1));
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: ListView(
                  children: [
                    CashierShiftSummary(
                      shift: own,
                      cashierName: identity.user!.fullName,
                    ),
                  ],
                ),
              ),
            ),
          );
        } on MainBackendException catch (e) {
          if (e.statusCode != 503) rethrow;
          markTestSkipped('CashierShifts disabled in baseline stack');
        }
      });
      await tester.pump();
      if (find.byType(CashierShiftSummary).evaluate().isNotEmpty) {
        expect(find.textContaining('205.000'), findsOneWidget);
        expect(find.textContaining('Đang mở'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
    skip: env['AICOS_BILL_STACK_URL'] == null,
  );
  testWidgets(
    'real test Gateway login and PAID session bill render in Flutter',
    (tester) async {
      final url = Uri.parse(env['AICOS_BILL_STACK_URL']!);
      expect(url.host, '127.0.0.1');
      expect(url.port, isNot(anyOf(8080, 8081, 5101)));
      final override = HttpOverrides.current;
      HttpOverrides.global = null;
      final transport = IOClient(HttpClient());
      HttpOverrides.global = override;
      final identity = MainIdentityRepository(
        MainBackendClient(baseUrl: url, client: transport),
      );
      final operations = MainOperationsRepository(identity);
      late MainTableDetailRepository detail;
      late MainSessionBillRepository payments;
      await tester.runAsync(() async {
        await identity.login(
          env['AICOS_BILL_STACK_LOGIN']!,
          env['AICOS_BILL_STACK_PASSWORD']!,
          branchId: env['AICOS_BILL_STACK_BRANCH'],
        );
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
      expect(detail.loadError, isNull);
      expect(payments.error, isNull);
      expect(payments.bill!.paid, isTrue);
      expect(payments.bill!.total, 105000);
      expect(detail.checkoutLocked, isTrue);
      await tester.runAsync(() async {
        // Real socket timeouts must use real timers, not the widget fake clock.
        await tester.pumpWidget(
          MaterialApp(
            home: SessionBillDetailScreen(
              repository: detail,
              payments: payments,
              canManageBill: true,
              staffName: identity.user!.fullName,
            ),
          ),
        );
        for (var i = 0; i < 100; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          if (!detail.isLoading && !payments.loading) break;
        }
      });
      await tester.pump();
      expect(find.textContaining('Đã thanh toán'), findsWidgets);
      expect(find.textContaining('105.000'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => tester.pumpWidget(const SizedBox.shrink()));
    },
    skip: env['AICOS_BILL_STACK_URL'] == null,
  );
}
