import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';

Future<void> openTable(WidgetTester tester, String code) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
  await tapTable(tester, Key('cashier-table-$code'));
  await settle(tester);
}

/// Scrolls the scrolling part of the detail so the button is on screen, applies the scroll, then taps it.
Future<void> tapVisible(WidgetTester tester, String key) async {
  if (payMenuItems.contains(key)) await openPayMenu(tester);
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

Future<void> startCollect(WidgetTester tester) async {
  await tapVisible(tester, 'cashier-collect-cash');
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> confirmCash(WidgetTester tester, {String? tendered}) async {
  if (tendered != null) {
    await tester.enterText(find.byKey(const Key('cash-tendered')), tendered);
    await tester.pump();
  }
  await tester.tap(find.byKey(const Key('cash-received')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cash-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('off by default', () {
    testWidgets(
      'a default build shows no way to collect money or open a shift',
      (tester) async {
        final (api, _) = await pumpCashier(tester);
        expect(find.byKey(const Key('shift-disabled')), findsOneWidget);
        expect(find.byKey(const Key('shift-close')), findsNothing);
        await openTable(tester, 'S01');
        expect(find.byKey(const Key('payments-disabled')), findsOneWidget);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(api.writes, isEmpty);
      },
    );
  });

  group('cash on a bill', () {
    testWidgets(
      'precheck, amount, explicit "received", then one command with a key',
      (tester) async {
        final (api, _) = await pumpCashier(tester, payments: true);
        await openTable(tester, 'S01');
        expect(find.byKey(const Key('cashier-pay-menu')), findsOneWidget);
        await openPayMenu(tester);
        expect(find.text('Tiền mặt · 90.000đ'), findsOneWidget);

        await startCollect(tester);
        expect(find.text('Thu tiền mặt'), findsOneWidget); // the dialog
        expect(api.reads.any((r) => r.contains('cash-precheck')), isTrue);
        // Nothing is sent by opening the dialog; the button is off until the cashier ticks "received".
        expect(api.cashPosts, isEmpty);
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('cash-confirm')))
              .onPressed,
          isNull,
        );
        await tester.enterText(
          find.byKey(const Key('cash-tendered')),
          '100000',
        );
        await tester.pump();
        expect(find.text('Tiền thối: 10.000đ'), findsOneWidget);
        await confirmCash(tester);

        expect(api.cashPosts, hasLength(1));
        final post = api.cashPosts.single;
        expect(post.key, isNotEmpty);
        expect(post.body['sessionId'], 's1');
        expect(post.body['amountTendered'], 100000);
        expect(post.body['confirmReceived'], true);
        expect(post.body['fingerprint'], hasLength(64));
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
        expect(find.textContaining('Tiền thối 10.000đ'), findsWidgets);
        expect(
          find.textContaining('Hệ thống đã ghi nhận thu tiền mặt'),
          findsOneWidget,
        );
        // Nothing left to collect.
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
      },
    );

    testWidgets('an amount below the bill cannot be confirmed', (tester) async {
      final (api, _) = await pumpCashier(tester, payments: true);
      await openTable(tester, 'S01');
      await startCollect(tester);
      await tester.enterText(find.byKey(const Key('cash-tendered')), '50000');
      await tester.tap(find.byKey(const Key('cash-received')));
      await tester.pump();
      expect(find.textContaining('còn thiếu 40.000đ'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('cash-confirm')))
            .onPressed,
        isNull,
      );
      expect(api.cashPosts, isEmpty);
    });

    testWidgets('backing out of the dialog sends nothing', (tester) async {
      final (api, _) = await pumpCashier(tester, payments: true);
      await openTable(tester, 'S01');
      await startCollect(tester);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.cashPosts, isEmpty);
      expect(find.byKey(const Key('cashier-pay-menu')), findsOneWidget);
    });

    testWidgets(
      'no open shift: the cashier is sent to open one, nothing is sent',
      (tester) async {
        final api = CashierApi()
          ..precheckAllowed = false
          ..hasOpenShift = false;
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await openPayMenu(tester);
        await tester.tap(find.byKey(const Key('cashier-collect-cash')));
        await tester.pumpAndSettle();
        expect(find.text('Chưa thể thu tiền mặt'), findsOneWidget);
        expect(find.byKey(const Key('cash-tendered')), findsNothing);
        await tester.tap(find.byKey(const Key('precheck-open-shift')));
        await tester.pumpAndSettle();
        // Back on the home screen where the shift is opened.
        expect(find.byKey(const Key('shift-open')), findsOneWidget);
        expect(api.cashPosts, isEmpty);
      },
    );

    testWidgets(
      'a bill that changed while the dialog was open is not collected',
      (tester) async {
        final (api, _) = await pumpCashier(tester, payments: true);
        await openTable(tester, 'S01');
        await startCollect(tester);
        // A new order arrives at the table: the Backend's bill is now a different bill.
        api.billVersion = 1;
        await confirmCash(tester);
        expect(api.cashPosts, isEmpty);
        expect(find.textContaining('vừa thay đổi'), findsOneWidget);
      },
    );

    testWidgets(
      'a lost answer blocks collecting again; resending uses the same key and records the money once',
      (tester) async {
        final api = CashierApi()..loseNextCashAnswer = true;
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await startCollect(tester);
        await confirmCash(tester);

        expect(find.byKey(const Key('payment-uncertain')), findsOneWidget);
        expect(api.cashPosts, hasLength(1));
        expect(api.s1Paid, isTrue); // the Backend did record it
        // The collect button is gone while the answer is unknown.
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);

        await tapVisible(tester, 'payment-retry');
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.cashPosts, hasLength(2));
        expect(api.cashPosts[1].key, api.cashPosts[0].key);
        expect(api.cashPosts[1].body, api.cashPosts[0].body);
        expect(find.byKey(const Key('payment-uncertain')), findsNothing);
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
      },
    );

    testWidgets(
      'after a lost answer, "check the bill" lets the hệ thống say it was paid, with no second command',
      (tester) async {
        final api = CashierApi()..loseNextCashAnswer = true;
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await startCollect(tester);
        await confirmCash(tester);
        await tapVisible(tester, 'payment-check');
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.cashPosts, hasLength(1));
        expect(find.byKey(const Key('payment-uncertain')), findsNothing);
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
        expect(find.textContaining('Không thu lại'), findsOneWidget);
      },
    );

    testWidgets('a refusal (409) explains and leaves nothing pending', (
      tester,
    ) async {
      final api = CashierApi()..refuseNextCashWith = 409;
      await pumpCashier(tester, api: api, payments: true);
      await openTable(tester, 'S01');
      await startCollect(tester);
      await confirmCash(tester);
      expect(find.byKey(const Key('payment-uncertain')), findsNothing);
      expect(api.s1Paid, isFalse);
      expect(find.byKey(const Key('cashier-pay-menu')), findsOneWidget);
    });

    testWidgets(
      'a lost answer on one table still blocks that table after switching tables and back',
      (tester) async {
        final api = CashierApi()..loseNextCashAnswer = true;
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await startCollect(tester);
        await confirmCash(tester);
        await tapTable(tester, const Key('cashier-table-S02'));
        await settle(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        expect(find.byKey(const Key('payment-uncertain')), findsOneWidget);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
      },
    );

    testWidgets(
      'a sign-in ended by the hệ thống while collecting returns to sign-in',
      (tester) async {
        final api = CashierApi()..refuseNextCashWith = 401;
        final (_, session) = await pumpCashier(
          tester,
          api: api,
          payments: true,
        );
        await openTable(tester, 'S01');
        await startCollect(tester);
        await confirmCash(tester);
        expect(session.signedIn, isFalse);
        expect(find.byKey(const Key('login-submit')), findsOneWidget);
      },
    );
  });

  group('cashier shift', () {
    testWidgets(
      'open: the opening cash and a key are sent once, then the shift shows',
      (tester) async {
        final api = CashierApi()..hasOpenShift = false;
        await pumpCashier(tester, api: api, payments: true);
        expect(find.byKey(const Key('shift-open')), findsOneWidget);
        await tester.tap(find.byKey(const Key('shift-open')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('shift-confirm')))
              .onPressed,
          isNull,
        );
        await tester.enterText(find.byKey(const Key('shift-cash')), '200000');
        await tester.pump();
        await tester.tap(find.byKey(const Key('shift-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.shiftPosts, hasLength(1));
        expect(api.shiftPosts.single.key, isNotEmpty);
        expect(api.shiftPosts.single.body['openingCash'], 200000);
        expect(api.shiftPosts.single.body['branchId'], 'branch-id');
        expect(find.text('ĐANG MỞ'), findsOneWidget);
        expect(find.byKey(const Key('shift-close')), findsOneWidget);
      },
    );

    testWidgets(
      'close: shows the expected cash and the difference, sends the counted cash with the shift version',
      (tester) async {
        final (api, _) = await pumpCashier(tester, payments: true);
        await tester.tap(find.byKey(const Key('shift-close')));
        await tester.pumpAndSettle();
        expect(find.text('125.000đ'), findsWidgets);
        await tester.enterText(find.byKey(const Key('shift-cash')), '120000');
        await tester.pump();
        expect(find.textContaining('-5.000đ'), findsOneWidget);
        await tester.tap(find.byKey(const Key('shift-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.shiftPosts, hasLength(1));
        expect(api.shiftPosts.single.path, endsWith('/shift-1/close'));
        expect(api.shiftPosts.single.body['countedCash'], 120000);
        expect(api.shiftPosts.single.body['version'], 1);
        expect(find.byKey(const Key('shift-open')), findsOneWidget);
      },
    );

    testWidgets(
      'a lost answer keeps the same request: resending uses the same key',
      (tester) async {
        final api = CashierApi()
          ..hasOpenShift = false
          ..loseNextShiftAnswer = true;
        await pumpCashier(tester, api: api, payments: true);
        await tester.tap(find.byKey(const Key('shift-open')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('shift-cash')), '100000');
        await tester.pump();
        await tester.tap(find.byKey(const Key('shift-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();
        // The answer was lost: no new "open" can be started, only the same request again.
        expect(find.byKey(const Key('shift-retry')), findsOneWidget);
        expect(find.byKey(const Key('shift-open')), findsNothing);
        await tester.tap(find.byKey(const Key('shift-retry')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.shiftPosts, hasLength(2));
        expect(api.shiftPosts[1].key, api.shiftPosts[0].key);
        expect(api.shiftPosts[1].body, api.shiftPosts[0].body);
        expect(find.byKey(const Key('shift-retry')), findsNothing);
        expect(find.text('ĐANG MỞ'), findsOneWidget);
      },
    );

    testWidgets('a refusal (409) explains and starts nothing pending', (
      tester,
    ) async {
      final api = CashierApi()
        ..hasOpenShift = false
        ..refuseNextShiftWith = 409;
      await pumpCashier(tester, api: api, payments: true);
      await tester.tap(find.byKey(const Key('shift-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('shift-cash')), '100000');
      await tester.pump();
      await tester.tap(find.byKey(const Key('shift-confirm')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Ca đã thay đổi'), findsOneWidget);
      expect(find.byKey(const Key('shift-retry')), findsNothing);
    });
  });

  for (final entry in {
    '640x480': const Size(640, 480),
    '1024x768': const Size(1024, 768),
    '1366x768': const Size(1366, 768),
  }.entries) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('payment area and dialogs fit at ${entry.key} @${scale}x', (
        tester,
      ) async {
        await pumpCashier(
          tester,
          size: entry.value,
          textScale: scale,
          payments: true,
        );
        expect(tester.takeException(), isNull);
        // In a short window the shift is a scroll away on the home list.
        await tapVisible(tester, 'shift-close');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Quay lại'));
        await tester.pumpAndSettle();
        await openTable(tester, 'S01');
        await startCollect(tester);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('cash-confirm')), findsOneWidget);
      });
    }
  }
}
