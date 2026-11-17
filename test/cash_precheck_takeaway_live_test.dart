import 'dart:io';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_order_detail_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/widgets/billing/cashier_order_action_bar.dart';
import 'package:aicos_mobile/widgets/billing/cash_collection_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

void main() {
  final env = Platform.environment;
  testWidgets(
    'real Takeaway Cash uses shared precheck and one Order settlement',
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
      await tester.runAsync(
        () => identity.login(
          env['AICOS_BILL_STACK_LOGIN']!,
          env['AICOS_BILL_STACK_PASSWORD']!,
          branchId: env['AICOS_BILL_STACK_BRANCH'],
        ),
      );
      final operations = MainOperationsRepository(identity);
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
        fail('Takeaway did not reach expected state.');
      }

      await tester.binding.setSurfaceSize(const Size(393, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: MainOrderDetailScreen(
              orderId: env['AICOS_TAKEAWAY_ORDER']!,
              branchId: env['AICOS_BILL_STACK_BRANCH']!,
              repository: operations,
            ),
          ),
        ),
      );
      final action = find.descendant(
        of: find.byType(CashierOrderActionBar),
        matching: find.text('Thanh toán'),
      );
      await waitFor(
        () =>
            action.evaluate().isNotEmpty &&
            tester
                    .widget<CashierOrderActionBar>(
                      find.byType(CashierOrderActionBar),
                    )
                    .onPay !=
                null,
      );
      await tester.runAsync(() => tester.tap(action));
      await waitFor(
        () => find.byType(CashCollectionForm).evaluate().isNotEmpty,
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.enterText(find.byType(TextField), '50000');
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.ensureVisible(find.text('Xác nhận đã nhận đủ tiền'));
      await tester.pump();
      await tester.runAsync(
        () => tester.tap(find.text('Xác nhận đã nhận đủ tiền')),
      );
      await waitFor(() => find.byType(CashCollectionForm).evaluate().isEmpty);
      var paid = false;
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(() async {
          final snapshot = await operations.settlement(
            env['AICOS_TAKEAWAY_ORDER']!,
            env['AICOS_BILL_STACK_BRANCH']!,
          );
          paid = snapshot?.state == 'Settled' && snapshot?.netReceived == 35000;
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump(const Duration(milliseconds: 50));
        if (paid) break;
      }
      expect(paid, true);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => tester.pumpWidget(const SizedBox.shrink()));
    },
    skip: env['AICOS_TAKEAWAY_ORDER'] == null,
  );
}
