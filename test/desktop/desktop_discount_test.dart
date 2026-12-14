import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;

Future<void> tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> openDiscount(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
  await tapTable(tester, const Key('cashier-table-S01'));
  await settle(tester);
  await tester.pumpAndSettle();
  await tapKey(tester, 'cashier-discount');
}

/// Fills the phone's discount form (amount, reason) and presses save, then confirms.
Future<void> save(
  WidgetTester tester,
  String amount,
  String reason, {
  bool confirm = true,
}) async {
  await tester.enterText(find.byType(TextFormField).at(0), amount);
  await tester.enterText(find.byType(TextFormField).at(1), reason);
  await tester.pump();
  final button = find.text('Lưu giảm giá');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
  if (confirm) {
    await tester.tap(find.byKey(const Key('discount-confirm')));
    await settle(tester);
    await tester.pumpAndSettle();
  }
}

void main() {
  group('setting a discount', () {
    testWidgets(
      'an amount is saved with the revision, fingerprint and reason under a key; the hệ thống then reports the new total',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        await openDiscount(tester);
        expect(find.text('Giảm giá · Bàn S01'), findsOneWidget);
        expect(find.text('Tạm tính: 90.000đ'), findsOneWidget);
        expect(find.text('Giảm hiện tại: 0đ'), findsOneWidget);

        await save(tester, '10000', '  Khách thân thiết  ');
        expect(api.discountPuts, hasLength(1));
        final put = api.discountPuts.single;
        expect(put.key, isNotEmpty);
        expect(put.body, {
          'expectedFingerprint': 'c' * 64,
          'expectedRevision': 0,
          'mode': 'AMOUNT',
          'value': 10000,
          'reason': 'Khách thân thiết',
        });
        expect(find.text('Hệ thống đã lưu giảm giá.'), findsOneWidget);
        expect(find.text('Giảm hiện tại: 10.000đ'), findsOneWidget);
        expect(find.text('Tổng thanh toán: 80.000đ'), findsOneWidget);
      },
    );

    testWidgets('a percentage is sent as PERCENT', (tester) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await openDiscount(tester);
      await tester.tap(find.text('Phần trăm (%)'));
      await tester.pumpAndSettle();
      await save(tester, '10', 'Khuyến mãi tại quầy');
      expect(api.discountPuts.single.body['mode'], 'PERCENT');
      expect(api.discountPuts.single.body['value'], 10);
      expect(find.text('Tổng thanh toán: 81.000đ'), findsOneWidget);
    });

    testWidgets('a discount can be removed with a confirmation', (
      tester,
    ) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await openDiscount(tester);
      await save(tester, '10000', 'Khách thân thiết');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'Gỡ vì nhập nhầm',
      );
      await tester.pump();
      final remove = find.text('Gỡ giảm giá');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(find.text('Gỡ giảm giá?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('discount-confirm')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(api.discountPuts, hasLength(2));
      expect(api.discountPuts[1].body['value'], 0);
      expect(api.discountPuts[1].body['expectedRevision'], 1);
      expect(find.text('Giảm hiện tại: 0đ'), findsOneWidget);
    });

    testWidgets(
      'an amount not below the subtotal or a short reason is not sent',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        await openDiscount(tester);
        await save(tester, '90000', 'Khách thân thiết', confirm: false);
        expect(find.text('Nhập số đồng nhỏ hơn tạm tính.'), findsOneWidget);
        await save(tester, '5000', 'ừ', confirm: false);
        expect(find.text('Nhập lý do tối thiểu 5 ký tự.'), findsOneWidget);
        expect(api.discountPuts, isEmpty);
      },
    );

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await openDiscount(tester);
      await save(tester, '10000', 'Khách thân thiết', confirm: false);
      expect(find.text('Áp dụng giảm giá?'), findsOneWidget);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.discountPuts, isEmpty);
    });

    testWidgets(
      'the hệ thống refusing to discount shows its reason and no form',
      (tester) async {
        final api = CashierApi()
          ..discountReasonCode = 'discount.promotion_exists';
        await pumpCashier(tester, api: api);
        await openDiscount(tester);
        expect(find.byKey(const Key('discount-blocked')), findsOneWidget);
        // It also says how to make the bill discountable again.
        expect(find.byKey(const Key('discount-hint')), findsOneWidget);
        expect(find.textContaining('Phiên đang có khuyến mãi'), findsOneWidget);
        expect(find.text('Lưu giảm giá'), findsNothing);
      },
    );

    testWidgets('a paid bill has no discount button', (tester) async {
      final api = CashierApi()
        ..s1Paid = true
        ..s1Tendered = 100000;
      await pumpCashier(tester, api: api);
      await tester.tap(find.byKey(const Key('cashier-tab-tables')));
      await settle(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-discount')), findsNothing);
    });
  });

  group('lost answers and refusals', () {
    testWidgets(
      'a lost answer keeps the same request: verifying sends the same key and body and saves one revision',
      (tester) async {
        final api = CashierApi()..loseNextDiscountAnswer = true;
        await pumpCashier(tester, api: api);
        await openDiscount(tester);
        await save(tester, '10000', 'Khách thân thiết');
        expect(find.textContaining('Chưa rõ kết quả lưu'), findsOneWidget);
        expect(find.text('Lưu giảm giá'), findsNothing);

        await tapKey(tester, 'discount-retry');
        expect(api.discountPuts, hasLength(2));
        expect(api.discountPuts[1].key, api.discountPuts[0].key);
        expect(api.discountPuts[1].body, api.discountPuts[0].body);
        expect(api.discountRevision, 1);
        expect(find.text('Giảm hiện tại: 10.000đ'), findsOneWidget);
      },
    );

    testWidgets(
      'a request that never arrived is sent again with the same key, once',
      (tester) async {
        final api = CashierApi()..dropNextDiscountBeforeApply = true;
        await pumpCashier(tester, api: api);
        await openDiscount(tester);
        await save(tester, '10000', 'Khách thân thiết');
        expect(api.discountRevision, 0);
        await tapKey(tester, 'discount-retry');
        expect(api.discountPuts, hasLength(2));
        expect(api.discountPuts[1].key, api.discountPuts[0].key);
        expect(api.discountRevision, 1);
      },
    );

    testWidgets('a refusal (409) is explained and leaves nothing pending', (
      tester,
    ) async {
      final api = CashierApi()..refuseNextDiscountWith = 409;
      await pumpCashier(tester, api: api);
      await openDiscount(tester);
      await save(tester, '10000', 'Khách thân thiết');
      expect(api.discountPuts, hasLength(1));
      expect(api.discountRevision, 0);
      expect(find.byKey(const Key('discount-retry')), findsNothing);
      await tapKey(tester, 'discount-refresh');
      expect(find.text('Lưu giảm giá'), findsOneWidget);
    });

    testWidgets(
      'leaving with an unanswered request, or an unsaved form, asks first',
      (tester) async {
        final api = CashierApi()..loseNextDiscountAnswer = true;
        await pumpCashier(tester, api: api);
        await openDiscount(tester);
        // An unsaved form.
        await tester.enterText(find.byType(TextFormField).at(0), '5000');
        await tester.pump();
        await tester.tap(find.byKey(const Key('discount-close')));
        await tester.pumpAndSettle();
        expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
        await tester.tap(find.text('Ở lại'));
        await tester.pumpAndSettle();
        // An unanswered request.
        await save(tester, '10000', 'Khách thân thiết');
        await tester.tap(find.byKey(const Key('discount-close')));
        await tester.pumpAndSettle();
        expect(find.text('Yêu cầu giảm giá chưa có phản hồi'), findsOneWidget);
        await tester.tap(find.byKey(const Key('discount-leave')));
        await tester.pumpAndSettle();
        expect(find.text('Giảm giá · Bàn S01'), findsNothing);
      },
    );
  });

  group('sizes', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'the discount dialog fits at ${entry.key} with text x$scale',
          (tester) async {
            final api = CashierApi()..loseNextDiscountAnswer = true;
            await pumpCashier(
              tester,
              api: api,
              size: entry.value,
              textScale: scale,
            );
            await openDiscount(tester);
            expect(tester.takeException(), isNull);
            await save(tester, '10000', 'Khách thân thiết');
            expect(tester.takeException(), isNull);
            expect(find.byKey(const Key('discount-retry')), findsOneWidget);
          },
        );
      }
    }
  });
}
