import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;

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

Future<void> openDialog(WidgetTester tester, String code) async {
  final button = find.byKey(Key('cancel-$code'));
  await reveal(tester, button);
  await tester.tap(button);
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> request(WidgetTester tester, String reason) async {
  await tester.enterText(find.byKey(const Key('cancel-reason')), reason);
  await tester.pump();
  await tester.tap(find.byKey(const Key('cancel-request')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('cancel-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('whole-order cancellation', () {
    testWidgets(
      'the request carries the session, the fingerprint and the reason with a key; the hệ thống completes it and the order shows as cancelled',
      (tester) async {
        final api = CashierApi()..addDineIn(status: 'Confirmed');
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await openDialog(tester, 'DI-001');
        expect(find.text('Hủy đơn DI-001'), findsOneWidget);
        await request(tester, '  Khách đổi ý  ');

        expect(api.orderCancelPosts, hasLength(1));
        final post = api.orderCancelPosts.single;
        expect(post.key, isNotEmpty);
        expect(post.body, {
          'expectedSessionId': 's1',
          'expectedFingerprint': 'a' * 64,
          'reason': 'Khách đổi ý',
        });
        expect(find.text('Đang kiểm tra và giữ phiếu tại Bar'), findsOneWidget);
        // The request is waiting for the Backend/Bar: it can be continued, not asked again.
        expect(find.byKey(const Key('cancel-reason')), findsNothing);
        await tapKey(tester, 'cancel-retry');
        expect(api.cancelRetries, ['di-1']);
        expect(find.text('Đã hủy đơn và phiếu Bar'), findsOneWidget);
        expect(api.orderCancelPosts, hasLength(1)); // never a second request

        await tapKey(tester, 'cancel-close');
        await reveal(tester, find.byKey(const Key('session-order-DI-001')));
        expect(find.text('Đã hủy'), findsWidgets);
      },
    );

    testWidgets('an order the Bar already has is not cancellable from here', (
      tester,
    ) async {
      final api = CashierApi()..addDineIn(status: 'Preparing');
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await openDialog(tester, 'DI-001');
      expect(find.byKey(const Key('cancel-not-allowed')), findsOneWidget);
      expect(find.byKey(const Key('cancel-reason')), findsNothing);
      expect(api.orderCancelPosts, isEmpty);
    });

    testWidgets('a reason shorter than 5 characters cannot be sent', (
      tester,
    ) async {
      final api = CashierApi()..addDineIn(status: 'Confirmed');
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await openDialog(tester, 'DI-001');
      await tester.enterText(find.byKey(const Key('cancel-reason')), 'ừ');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('cancel-request')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final api = CashierApi()..addDineIn(status: 'Confirmed');
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await openDialog(tester, 'DI-001');
      await tester.enterText(
        find.byKey(const Key('cancel-reason')),
        'Khách đổi ý',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('cancel-request')));
      await tester.pumpAndSettle();
      expect(find.text('Yêu cầu hủy cả đơn?'), findsOneWidget);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.orderCancelPosts, isEmpty);
    });

    testWidgets(
      'a lost answer keeps the same request: checking it sends the same key and body and creates one request',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(status: 'Confirmed')
          ..loseNextCancelAnswer = true;
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await openDialog(tester, 'DI-001');
        await request(tester, 'Khách đổi ý');
        expect(find.textContaining('Chưa rõ kết quả'), findsOneWidget);
        // No new request can be written while this one is unanswered.
        expect(find.byKey(const Key('cancel-reason')), findsNothing);

        await tapKey(tester, 'cancel-retry');
        expect(api.orderCancelPosts, hasLength(2));
        expect(api.orderCancelPosts[1].key, api.orderCancelPosts[0].key);
        expect(api.orderCancelPosts[1].body, api.orderCancelPosts[0].body);
        expect(api.cancelOps, hasLength(1));
        expect(find.byKey(const Key('cancel-operation')), findsOneWidget);
      },
    );

    testWidgets(
      'a request that never arrived is sent again with the same key, once',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(status: 'Confirmed')
          ..dropNextCancelBeforeApply = true;
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await openDialog(tester, 'DI-001');
        await request(tester, 'Khách đổi ý');
        expect(api.cancelOps, isEmpty);
        await tapKey(tester, 'cancel-retry');
        expect(api.orderCancelPosts, hasLength(2));
        expect(api.orderCancelPosts[1].key, api.orderCancelPosts[0].key);
        expect(api.cancelOps, hasLength(1));
      },
    );

    testWidgets(
      'leaving while the request has no answer asks first; opening again still finds it unanswered',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(status: 'Confirmed')
          ..loseNextCancelAnswer = true;
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await openDialog(tester, 'DI-001');
        await request(tester, 'Khách đổi ý');

        await tester.tap(find.byKey(const Key('cancel-close')));
        await tester.pumpAndSettle();
        expect(find.text('Yêu cầu hủy chưa có phản hồi'), findsOneWidget);
        await tester.tap(find.text('Ở lại'));
        await tester.pumpAndSettle();
        expect(find.text('Hủy đơn DI-001'), findsOneWidget);

        await tester.tap(find.byKey(const Key('cancel-close')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cancel-leave')));
        await tester.pumpAndSettle();
        expect(find.text('Hủy đơn DI-001'), findsNothing);

        await openDialog(tester, 'DI-001');
        expect(find.byKey(const Key('cancel-retry')), findsOneWidget);
        expect(find.byKey(const Key('cancel-reason')), findsNothing);
      },
    );

    testWidgets(
      'a request the hệ thống already holds is shown with the way to continue it, not the form',
      (tester) async {
        final api = CashierApi();
        final order = api.addDineIn(status: 'Confirmed');
        api.cancelOps['di-1'] = api.cancelOperation(order);
        await pumpCashier(tester, api: api);
        await openS01(tester);
        await openDialog(tester, 'DI-001');
        expect(find.byKey(const Key('cancel-operation')), findsOneWidget);
        expect(find.byKey(const Key('cancel-retry')), findsOneWidget);
        expect(find.byKey(const Key('cancel-reason')), findsNothing);
        expect(api.orderCancelPosts, isEmpty);
      },
    );

    testWidgets('a refusal (409) is explained and leaves nothing pending', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(status: 'Confirmed')
        ..refuseNextCancelWith = 409;
      await pumpCashier(tester, api: api);
      await openS01(tester);
      await openDialog(tester, 'DI-001');
      await request(tester, 'Khách đổi ý');
      expect(api.orderCancelPosts, hasLength(1));
      expect(api.cancelOps, isEmpty);
      expect(find.byKey(const Key('cancel-retry')), findsNothing);
      // Reloading shows the form again: the cashier may ask once more, with a new request.
      await tapKey(tester, 'cancel-refresh');
      expect(find.byKey(const Key('cancel-reason')), findsOneWidget);
    });
  });

  group('sizes', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'the cancel dialog fits at ${entry.key} with text x$scale',
          (tester) async {
            final api = CashierApi()
              ..addDineIn(status: 'Confirmed')
              ..loseNextCancelAnswer = true;
            await pumpCashier(
              tester,
              api: api,
              size: entry.value,
              textScale: scale,
            );
            await openS01(tester);
            await openDialog(tester, 'DI-001');
            expect(tester.takeException(), isNull);
            await tester.enterText(
              find.byKey(const Key('cancel-reason')),
              'Khách đổi ý',
            );
            await tester.pump();
            await tester.ensureVisible(find.byKey(const Key('cancel-request')));
            await tester.tap(find.byKey(const Key('cancel-request')));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(const Key('cancel-confirm')));
            await settle(tester);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.byKey(const Key('cancel-retry')), findsOneWidget);
          },
        );
      }
    }
  });
}
