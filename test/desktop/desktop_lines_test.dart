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

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

/// Table S01 → the cancel dialog of DI-001 → "reduce the order".
Future<void> openLines(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
  await tapTable(tester, const Key('cashier-table-S01'));
  await settle(tester);
  await tester.pumpAndSettle();
  final button = find.byKey(const Key('cancel-DI-001'));
  await reveal(tester, button);
  await tester.tap(button);
  await settle(tester);
  await tester.pumpAndSettle();
  await tapKey(tester, 'cancel-lines-open');
}

Future<void> chooseOne(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('lines-plus-item-di-1')));
  await tester.pump();
}

Future<void> requestLines(WidgetTester tester, String reason) async {
  await chooseOne(tester);
  await tester.enterText(find.byKey(const Key('lines-reason')), reason);
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('lines-request')));
  await tester.tap(find.byKey(const Key('lines-request')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('lines-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('reducing an order', () {
    testWidgets(
      'one cup is taken off: the request carries the lines, the fingerprint and the reason with a key; the order keeps the other cup',
      (tester) async {
        final api = CashierApi()..addDineIn(status: 'Confirmed');
        await pumpCashier(tester, api: api);
        await openLines(tester);
        expect(find.text('Hủy bớt món · DI-001'), findsOneWidget);
        expect(find.text('2 × Phin Sữa Đá'), findsWidgets);
        await requestLines(tester, '  Khách gọi nhầm một ly  ');

        expect(api.lineCancelPosts, hasLength(1));
        final post = api.lineCancelPosts.single;
        expect(post.key, isNotEmpty);
        expect(post.body, {
          'expectedSessionId': 's1',
          'expectedFingerprint': 'b' * 64,
          'reason': 'Khách gọi nhầm một ly',
          'lines': [
            {'itemId': 'item-di-1', 'quantity': 1},
          ],
        });
        expect(find.byKey(const Key('lines-operation')), findsOneWidget);
        // Waiting for the Bar: it can be continued, never asked again.
        expect(find.byKey(const Key('lines-reason')), findsNothing);
        await tapKey(tester, 'lines-retry');
        expect(api.cancelRetries, ['di-1']);
        expect(
          find.text('Đã hủy bớt món và cập nhật phiếu Bar'),
          findsOneWidget,
        );
        expect(api.lineCancelPosts, hasLength(1));
        // The order is still there with one cup.
        expect(api.allOrders['di-1']!['status'], 'Confirmed');

        await tapKey(tester, 'lines-close');
        await tapKey(tester, 'cancel-close');
        await reveal(tester, find.text('1 × Phin Sữa Đá'));
        expect(find.text('1 × Phin Sữa Đá'), findsOneWidget);
      },
    );

    testWidgets(
      'all the cups cannot be taken off here: that is a whole-order cancel',
      (tester) async {
        final api = CashierApi()..addDineIn(status: 'Confirmed');
        await pumpCashier(tester, api: api);
        await openLines(tester);
        await tester.tap(find.byKey(const Key('lines-plus-item-di-1')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('lines-plus-item-di-1')));
        await tester.pump();
        expect(find.byKey(const Key('lines-all-chosen')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('lines-reason')),
          'Khách gọi nhầm',
        );
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('lines-request')))
              .onPressed,
          isNull,
        );
      },
    );

    testWidgets(
      'nothing chosen, or a reason shorter than 5 characters, cannot be sent',
      (tester) async {
        final api = CashierApi()..addDineIn(status: 'Confirmed');
        await pumpCashier(tester, api: api);
        await openLines(tester);
        await tester.enterText(
          find.byKey(const Key('lines-reason')),
          'Khách gọi nhầm',
        );
        await tester.pump();
        FilledButton button() =>
            tester.widget<FilledButton>(find.byKey(const Key('lines-request')));
        expect(button().onPressed, isNull); // no cup chosen
        await chooseOne(tester);
        expect(button().onPressed, isNotNull);
        await tester.enterText(find.byKey(const Key('lines-reason')), 'ừ');
        await tester.pump();
        expect(button().onPressed, isNull); // reason too short
        expect(api.lineCancelPosts, isEmpty);
      },
    );

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final api = CashierApi()..addDineIn(status: 'Confirmed');
      await pumpCashier(tester, api: api);
      await openLines(tester);
      await chooseOne(tester);
      await tester.enterText(
        find.byKey(const Key('lines-reason')),
        'Khách gọi nhầm',
      );
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('lines-request')));
      await tester.tap(find.byKey(const Key('lines-request')));
      await tester.pumpAndSettle();
      expect(find.text('Yêu cầu hủy bớt món?'), findsOneWidget);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.lineCancelPosts, isEmpty);
    });

    testWidgets(
      'a lost answer keeps the same request: checking it sends the same key and body and creates one request',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(status: 'Confirmed')
          ..loseNextCancelAnswer = true;
        await pumpCashier(tester, api: api);
        await openLines(tester);
        await requestLines(tester, 'Khách gọi nhầm');
        expect(find.textContaining('Chưa rõ kết quả'), findsOneWidget);
        expect(find.byKey(const Key('lines-reason')), findsNothing);

        await tapKey(tester, 'lines-retry');
        expect(api.lineCancelPosts, hasLength(2));
        expect(api.lineCancelPosts[1].key, api.lineCancelPosts[0].key);
        expect(api.lineCancelPosts[1].body, api.lineCancelPosts[0].body);
        expect(api.cancelOps, hasLength(1));
      },
    );

    testWidgets(
      'a request that never arrived is sent again with the same key, once',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(status: 'Confirmed')
          ..dropNextCancelBeforeApply = true;
        await pumpCashier(tester, api: api);
        await openLines(tester);
        await requestLines(tester, 'Khách gọi nhầm');
        expect(api.cancelOps, isEmpty);
        await tapKey(tester, 'lines-retry');
        expect(api.lineCancelPosts, hasLength(2));
        expect(api.lineCancelPosts[1].key, api.lineCancelPosts[0].key);
        expect(api.cancelOps, hasLength(1));
      },
    );

    testWidgets('leaving while the request has no answer asks first', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(status: 'Confirmed')
        ..loseNextCancelAnswer = true;
      await pumpCashier(tester, api: api);
      await openLines(tester);
      await requestLines(tester, 'Khách gọi nhầm');
      await tester.tap(find.byKey(const Key('lines-close')));
      await tester.pumpAndSettle();
      expect(find.text('Yêu cầu hủy bớt chưa có phản hồi'), findsOneWidget);
      await tester.tap(find.text('Ở lại'));
      await tester.pumpAndSettle();
      expect(find.text('Hủy bớt món · DI-001'), findsOneWidget);
    });

    testWidgets('a refusal (409) is explained and leaves nothing pending', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(status: 'Confirmed')
        ..refuseNextCancelWith = 409;
      await pumpCashier(tester, api: api);
      await openLines(tester);
      await requestLines(tester, 'Khách gọi nhầm');
      expect(api.lineCancelPosts, hasLength(1));
      expect(api.cancelOps, isEmpty);
      expect(find.byKey(const Key('lines-retry')), findsNothing);
      await tapKey(tester, 'lines-refresh');
      expect(find.byKey(const Key('lines-reason')), findsOneWidget);
    });
  });

  group('sizes', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'the reduce dialog fits at ${entry.key} with text x$scale',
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
            await openLines(tester);
            expect(tester.takeException(), isNull);
            await requestLines(tester, 'Khách gọi nhầm');
            expect(tester.takeException(), isNull);
            expect(find.byKey(const Key('lines-retry')), findsOneWidget);
          },
        );
      }
    }
  });
}
