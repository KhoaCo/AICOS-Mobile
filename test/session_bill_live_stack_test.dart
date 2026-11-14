import 'dart:io';

import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_cashier_shift_repository.dart';
import 'package:aicos_mobile/widgets/billing/cashier_shift_summary.dart';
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
