import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;

/// Scrolls the detail list (a lazily built ListView) until [target] has been built, then makes it visible.
Future<void> reveal(WidgetTester tester, Finder target) async {
  // The orders of the session are on their own tab of the table detail.
  if (target.evaluate().isEmpty) await showDetailTab(tester, 'orders');
  for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -80));
    await tester.pump();
  }
  await tester.ensureVisible(target);
  await tester.pump();
}

Future<void> openS01(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
  await tapTable(tester, const Key('cashier-table-S01'));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await reveal(tester, finder);
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> serve(WidgetTester tester, String code) async {
  await tapKey(tester, 'serve-$code');
  await tester.tap(find.byKey(const Key('serve-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> closeSession(WidgetTester tester) async {
  await tapKey(tester, 'cashier-close-session');
  await tester.tap(find.byKey(const Key('close-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

bool enabled(WidgetTester tester, String key) =>
    tester.widget<OutlinedButton>(find.byKey(Key(key))).onPressed != null;

void main() {
  group('orders of the session', () {
    testWidgets(
      'the session orders are listed with items and state; only a Ready whole order has the hand-over; other sessions are not shown',
      (tester) async {
        final api = CashierApi()
          ..addDineIn()
          ..addDineIn(id: 'di-2', code: 'DI-002', status: 'Preparing');
        api.addDineIn(id: 'di-9', code: 'DI-009')['tableSessionId'] = 's9';
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await reveal(tester, find.byKey(const Key('session-order-DI-001')));

        expect(find.byKey(const Key('session-order-DI-001')), findsOneWidget);
        await reveal(tester, find.byKey(const Key('session-order-DI-002')));
        expect(find.byKey(const Key('session-order-DI-002')), findsOneWidget);
        expect(find.byKey(const Key('session-order-DI-009')), findsNothing);
        expect(find.byKey(const Key('serve-DI-001')), findsOneWidget);
        expect(find.byKey(const Key('serve-DI-002')), findsNothing);
        // The session's own bill named the orders (the order list has no session), and nothing was written.
        expect(
          api.reads.any((r) => r.endsWith('/orders/qr/sessions/s1/bill')),
          isTrue,
        );
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('a session without orders says so', (tester) async {
      await pumpCashier(tester);
      await openS01(tester);
      await reveal(tester, find.byKey(const Key('session-orders-empty')));
      expect(find.byKey(const Key('session-orders-empty')), findsOneWidget);
    });

    testWidgets('a failed read of the orders does not hide the bill', (
      tester,
    ) async {
      final api = CashierApi()..ordersListFails = true;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);
      await reveal(tester, find.byKey(const Key('session-orders-error')));
      expect(find.byKey(const Key('session-orders-error')), findsOneWidget);
    });

    testWidgets(
      'a per-cup order points to the phone and has no hand-over button',
      (tester) async {
        final api = CashierApi()..addDineIn(mode: 'PerCup');
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await reveal(tester, find.byKey(const Key('session-order-DI-001')));
        expect(find.textContaining('Phục vụ từng ly'), findsOneWidget);
        expect(find.byKey(const Key('serve-DI-001')), findsNothing);
      },
    );
  });

  group('handing a table order over', () {
    testWidgets(
      'after the confirmation one request is sent and the order shows as delivered',
      (tester) async {
        final api = CashierApi()..addDineIn();
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await serve(tester, 'DI-001');
        expect(api.deliverPosts, ['di-1']);
        await reveal(tester, find.textContaining('Đã giao món của đơn'));
        expect(find.textContaining('Đã giao món của đơn'), findsOneWidget);
        expect(find.byKey(const Key('serve-DI-001')), findsNothing);
        expect(find.textContaining('Giao lúc'), findsOneWidget);
      },
    );

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final api = CashierApi()..addDineIn();
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await tapKey(tester, 'serve-DI-001');
      expect(find.text('Giao món cho bàn?'), findsOneWidget);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.deliverPosts, isEmpty);
    });

    testWidgets('a lost answer is settled by reading the order again', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn()
        ..loseNextDeliverAnswer = true;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await serve(tester, 'DI-001');
      expect(api.deliverPosts, hasLength(1));
      await reveal(tester, find.textContaining('phản hồi bị mất'));
      expect(find.textContaining('phản hồi bị mất'), findsOneWidget);
      expect(find.byKey(const Key('serve-DI-001')), findsNothing);
    });

    testWidgets('a request that never arrived keeps the button and says so', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn()
        ..dropNextDeliverBeforeApply = true;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await serve(tester, 'DI-001');
      await reveal(tester, find.textContaining('Chưa nhận được phản hồi'));
      expect(find.textContaining('Chưa nhận được phản hồi'), findsOneWidget);
      expect(find.byKey(const Key('serve-DI-001')), findsOneWidget);
    });

    testWidgets('a refusal (409) is explained', (tester) async {
      final api = CashierApi()
        ..addDineIn()
        ..refuseNextDeliverWith = 409;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await serve(tester, 'DI-001');
      await reveal(
        tester,
        find.textContaining('Đơn đã thay đổi hoặc đã được giao'),
      );
      expect(
        find.textContaining('Đơn đã thay đổi hoặc đã được giao'),
        findsOneWidget,
      );
    });
  });

  group('ending the session', () {
    testWidgets('an unpaid bill cannot be closed: the button is off', (
      tester,
    ) async {
      final api = CashierApi()..allowClose();
      await pumpCashier(tester, api: api);
      await openS01(tester);
      // Even with the Backend allowing it, the bill is not paid.
      expect(enabled(tester, 'cashier-close-session'), isFalse);
    });

    testWidgets(
      'paid, but the hệ thống gives no answer on closing: the button is off and says why',
      (tester) async {
        final api = CashierApi()
          ..s1Paid = true
          ..s1Tendered = 100000;
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await reveal(tester, find.byKey(const Key('close-unknown')));
        expect(find.byKey(const Key('close-unknown')), findsOneWidget);
        expect(enabled(tester, 'cashier-close-session'), isFalse);
      },
    );

    testWidgets(
      'paid, but the hệ thống says it cannot close: its reasons are shown, the button is off, nothing is sent',
      (tester) async {
        final api = CashierApi()
          ..s1Paid = true
          ..s1Tendered = 100000
          ..blockClose(['qr.session_unserved']);
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await reveal(tester, find.byKey(const Key('close-blocked')));
        expect(find.text('Còn món chưa có xác nhận phục vụ.'), findsOneWidget);
        expect(enabled(tester, 'cashier-close-session'), isFalse);
        expect(api.closePosts, isEmpty);
      },
    );

    testWidgets(
      'paid and allowed: after the confirmation the session is closed on both services and the table is released',
      (tester) async {
        final api = CashierApi()
          ..s1Paid = true
          ..s1Tendered = 100000
          ..allowClose();
        await pumpCashier(tester, api: api);
        await openS01(tester);
        expect(enabled(tester, 'cashier-close-session'), isTrue);
        await closeSession(tester);
        expect(api.closePosts, hasLength(1));
        expect(api.s1Closed, isTrue);
        // The tables were read again: the session is gone.
        expect(find.textContaining('Bàn chưa có phiên'), findsOneWidget);
        expect(find.byKey(const Key('cashier-close-session')), findsNothing);
      },
    );

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final api = CashierApi()
        ..s1Paid = true
        ..s1Tendered = 100000
        ..allowClose();
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await tapKey(tester, 'cashier-close-session');
      expect(find.text('Kết thúc phiên phục vụ?'), findsOneWidget);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.closePosts, isEmpty);
      expect(api.s1Closed, isFalse);
    });

    testWidgets(
      'every round paid on its own (no bill) and the hệ thống allows it: the button is on, and closing releases the table',
      (tester) async {
        final api = CashierApi()
          ..s1BillEmpty = true
          ..allowClose();
        await pumpCashier(tester, api: api);
        await openS01(tester);
        expect(enabled(tester, 'cashier-close-session'), isTrue);
        await closeSession(tester);
        expect(api.closePosts, hasLength(1));
        expect(api.s1Closed, isTrue);
        expect(find.textContaining('Bàn chưa có phiên'), findsOneWidget);
        expect(find.byKey(const Key('cashier-close-session')), findsNothing);
      },
    );

    testWidgets(
      'no bill and the hệ thống says it cannot close, or gives no answer: the button stays off and nothing is sent',
      (tester) async {
        final blocked = CashierApi()
          ..s1BillEmpty = true
          ..blockClose(['qr.session_unserved']);
        await pumpCashier(tester, api: blocked);
        await openS01(tester);
        expect(enabled(tester, 'cashier-close-session'), isFalse);
        expect(blocked.closePosts, isEmpty);
      },
    );

    testWidgets('no bill and no answer on closing: the button stays off', (
      tester,
    ) async {
      final api = CashierApi()..s1BillEmpty = true;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      expect(enabled(tester, 'cashier-close-session'), isFalse);
      expect(api.closePosts, isEmpty);
    });

    testWidgets(
      'no bill: a lost answer is settled by reading, the session is closed',
      (tester) async {
        final api = CashierApi()
          ..s1BillEmpty = true
          ..allowClose()
          ..loseNextCloseAnswer = true;
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await closeSession(tester);
        expect(api.closePosts, hasLength(1));
        expect(api.s1Closed, isTrue);
        expect(find.textContaining('Bàn chưa có phiên'), findsOneWidget);
      },
    );

    testWidgets('a lost answer is settled by reading: the session is closed', (
      tester,
    ) async {
      final api = CashierApi()
        ..s1Paid = true
        ..s1Tendered = 100000
        ..allowClose()
        ..loseNextCloseAnswer = true;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await closeSession(tester);
      expect(api.closePosts, hasLength(1));
      expect(api.s1Closed, isTrue);
      expect(find.textContaining('Bàn chưa có phiên'), findsOneWidget);
    });

    testWidgets(
      'a request that never arrived is not shown as closed; pressing again closes it',
      (tester) async {
        final api = CashierApi()
          ..s1Paid = true
          ..s1Tendered = 100000
          ..allowClose()
          ..dropNextCloseBeforeApply = true;
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await closeSession(tester);
        expect(api.s1Closed, isFalse);
        await reveal(
          tester,
          find.textContaining('Chưa xác nhận đã đóng phiên'),
        );
        expect(
          find.textContaining('Chưa xác nhận đã đóng phiên'),
          findsOneWidget,
        );
        expect(enabled(tester, 'cashier-close-session'), isTrue);

        await closeSession(tester);
        expect(api.closePosts, hasLength(2));
        expect(api.s1Closed, isTrue);
      },
    );

    testWidgets('a refusal (409) leaves the session open and says why', (
      tester,
    ) async {
      final api = CashierApi()
        ..s1Paid = true
        ..s1Tendered = 100000
        ..allowClose()
        ..refuseNextCloseWith = 409;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await closeSession(tester);
      expect(api.s1Closed, isFalse);
      expect(find.byKey(const Key('cashier-close-session')), findsOneWidget);
    });
  });

  group('sizes', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'table detail with orders and the end-session button fits at ${entry.key} with text x$scale',
          (tester) async {
            final api = CashierApi()
              ..s1Paid = true
              ..s1Tendered = 100000
              ..allowClose()
              ..addDineIn()
              ..addDineIn(id: 'di-2', code: 'DI-002', status: 'Preparing');
            await pumpCashier(
              tester,
              api: api,
              size: entry.value,
              textScale: scale,
            );
            await openS01(tester);
            expect(tester.takeException(), isNull);
            await reveal(tester, find.byKey(const Key('serve-DI-001')));
            expect(find.byKey(const Key('serve-DI-001')), findsOneWidget);
            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('cashier-close-session')),
              findsOneWidget,
            );
          },
        );
      }
    }
  });
}
