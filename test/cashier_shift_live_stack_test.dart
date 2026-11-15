import 'dart:io';

import 'package:aicos_mobile/repositories/main_cashier_shift_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/screens/main_cashier_shift_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/cashier_shift_money_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

void main() {
  final env = Platform.environment;
  for (final closing in [false, true]) {
    final step = closing ? 'CLOSE' : 'OPEN';
    testWidgets(
      'real shift $step UI persists a confirmed count and reloads history',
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
        await tester.runAsync(
          () => identity.login(
            env['AICOS_BILL_STACK_LOGIN']!,
            env['AICOS_BILL_STACK_PASSWORD']!,
            branchId: repo.branchId,
          ),
        );
        final before = (await tester.runAsync(repo.shifts))!;
        final actor = identity.user!.id;
        final active = before
            .where((s) => s['cashierId'] == actor && s['status'] == 'OPEN')
            .toList();
        expect(active, hasLength(closing ? 1 : 0));
        final cash = closing
            ? (active.single['expectedCash'] as num).toInt()
            : 100000;
        if (closing) {
          expect(active.single['id'], env['AICOS_EXPECT_SHIFT_ID']);
          expect(active.single['cashCollected'], 35000);
          expect(cash, 135000);
        }
        await tester.binding.setSurfaceSize(const Size(393, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        Future<void> waitFor(bool Function() ready) async {
          for (var i = 0; i < 100; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)),
            );
            await tester.pump(const Duration(milliseconds: 50));
            if (ready()) return;
          }
          fail(
            'Shift UI did not reach the expected state; no success inferred.',
          );
        }

        await tester.runAsync(
          () => tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: MainCashierShiftScreen(
                repository: repo,
                branchName: 'Test Branch',
              ),
            ),
          ),
        );
        await waitFor(
          () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
        );
        expect(find.text('Test cashier'), findsOneWidget);
        final action = find.text(closing ? 'Kết ca / Đối soát' : 'Mở ca');
        await tester.ensureVisible(action);
        // Start async UI handlers in real time so sockets are not tied to FakeAsync.
        await tester.runAsync(() => tester.tap(action));
        await waitFor(
          () => find.byType(CashierShiftMoneyForm).evaluate().isNotEmpty,
        );
        // The parent keeps its progress indicator active while the form is open.
        await tester.pump(const Duration(milliseconds: 350));
        final form = find.byType(CashierShiftMoneyForm);
        final fields = find.descendant(
          of: form,
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.at(0), '$cash');
        await tester.enterText(
          fields.at(1),
          closing ? 'Mobile matched count' : 'Mobile opening count',
        );
        await tester.pump();
        final confirm = find.text(
          closing ? 'XÁC NHẬN KẾT CA' : 'XÁC NHẬN MỞ CA',
        );
        expect(
          tester
              .widget<FilledButton>(
                find.ancestor(of: confirm, matching: find.byType(FilledButton)),
              )
              .onPressed,
          isNull,
        );
        final unchanged = (await tester.runAsync(repo.shifts))!;
        expect(
          unchanged.map((s) => [s['id'], s['status'], s['version']]).toList(),
          before.map((s) => [s['id'], s['status'], s['version']]).toList(),
        );
        await tester.ensureVisible(find.byType(CheckboxListTile));
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();
        await tester.ensureVisible(confirm);
        await tester.runAsync(() => tester.tap(confirm));
        await waitFor(
          () =>
              form.evaluate().isEmpty &&
              find.byType(LinearProgressIndicator).evaluate().isEmpty &&
              !repo.sending,
        );
        expect(repo.uncertain, false);
        final rows = (await tester.runAsync(repo.shifts))!;
        final own = rows.where((s) => s['cashierId'] == actor).toList();
        final row = closing
            ? own.singleWhere((s) => s['id'] == env['AICOS_EXPECT_SHIFT_ID'])
            : own.singleWhere((s) => s['status'] == 'OPEN');
        expect(row['branchId'], repo.branchId);
        expect(row['status'], closing ? 'CLOSED' : 'OPEN');
        expect(row['openingCash'], 100000);
        expect(row['qrCollected'], isNull);
        expect(rows.length, before.length + (closing ? 0 : 1));
        if (closing) {
          expect(row['countedCash'], cash);
          expect(row['difference'], 0);
          expect(row['closingNote'], 'Mobile matched count');
        }
        expect(
          find.text('${row['code']} · ${closing ? 'Đã kết ca' : 'Đang mở'}'),
          findsWidgets,
        );
        await tester.runAsync(() => tester.tap(find.byTooltip('Tải lại ca')));
        await waitFor(
          () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
        );
        final reloaded = (await tester.runAsync(repo.shifts))!;
        expect(
          reloaded.singleWhere((s) => s['id'] == row['id'])['version'],
          row['version'],
        );
        expect(reloaded.length, rows.length);
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => tester.pumpWidget(const SizedBox.shrink()));
      },
      skip: env['AICOS_MONEY_SHIFT_STEP'] != step,
    );
  }
}
