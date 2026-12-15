import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_discount_test.dart' show save;
import 'desktop_takeaway_test.dart'
    show openTakeaway, payCash, payWith, reveal, selectOrder, tapKey;

Future<CashierApi> _open(
  WidgetTester tester,
  CashierApi api, {
  bool openDialog = false,
}) async {
  await pumpCashier(tester, api: api, payments: true);
  await openTakeaway(tester);
  await selectOrder(tester, 'TA-001');
  // The progress bar above the items pushes the totals below the first screen of the list.
  await reveal(tester, find.byKey(const Key('takeaway-amount')));
  if (openDialog) {
    await reveal(tester, find.byKey(const Key('takeaway-discount-edit')));
    await tapKey(tester, 'takeaway-discount-edit');
  }
  return api;
}

bool _on(String key) => find.byKey(Key(key)).evaluate().isNotEmpty;

String _text(String key) =>
    (find.byKey(Key(key)).evaluate().single.widget as Text).data!;

Future<void> _close(WidgetTester tester) => tapKey(tester, 'discount-close');

void main() {
  group('discount of a takeaway or counter order', () {
    testWidgets('an unpaid order shows its totals and a discount button', (
      tester,
    ) async {
      await _open(tester, CashierApi()..addTakeaway());
      expect(_text('takeaway-subtotal'), '90.000đ');
      expect(_text('takeaway-discount'), '0đ');
      expect(_text('takeaway-amount'), '90.000đ');
      expect(_on('takeaway-discount-edit'), isTrue);
    });

    testWidgets(
      'an amount is saved under the order and the order shows what the hệ thống says',
      (tester) async {
        final api = await _open(
          tester,
          CashierApi()..addTakeaway(),
          openDialog: true,
        );
        expect(find.text('Giảm giá · Đơn TA-001'), findsOneWidget);
        expect(find.text('Tạm tính: 90.000đ'), findsOneWidget);
        await save(tester, '10000', '  Khách thân thiết  ');
        expect(api.orderDiscountPuts, hasLength(1));
        final put = api.orderDiscountPuts.single;
        expect(put.key, isNotEmpty);
        expect(put.body, {
          'expectedFingerprint': 'd' * 64,
          'expectedRevision': 0,
          'mode': 'AMOUNT',
          'value': 10000,
          'reason': 'Khách thân thiết',
        });
        expect(find.text('Hệ thống đã lưu giảm giá.'), findsOneWidget);
        expect(find.text('Tổng thanh toán: 80.000đ'), findsOneWidget);
        await _close(tester);
        expect(_text('takeaway-discount'), '-10.000đ');
        expect(_text('takeaway-amount'), '80.000đ');
        // The table's discount was not touched.
        expect(api.discountPuts, isEmpty);
      },
    );

    testWidgets('a percentage is sent as PERCENT', (tester) async {
      final api = await _open(
        tester,
        CashierApi()..addTakeaway(),
        openDialog: true,
      );
      await tester.tap(find.text('Phần trăm (%)'));
      await tester.pumpAndSettle();
      await save(tester, '10', 'Khuyến mãi tại quầy');
      expect(api.orderDiscountPuts.single.body['mode'], 'PERCENT');
      expect(api.orderDiscountPuts.single.body['value'], 10);
      await _close(tester);
      expect(_text('takeaway-amount'), '81.000đ');
    });

    testWidgets('a counter order can be discounted too', (tester) async {
      final api = await _open(
        tester,
        CashierApi()..addTakeaway(counter: true),
        openDialog: true,
      );
      await save(tester, '5000', 'Khách quen');
      await _close(tester);
      expect(api.orderDiscountPuts, hasLength(1));
      expect(_text('takeaway-amount'), '85.000đ');
    });

    testWidgets('the footer has a labelled button that opens the dialog', (
      tester,
    ) async {
      final api = await _open(tester, CashierApi()..addTakeaway());
      await reveal(tester, find.byKey(const Key('takeaway-discount-apply')));
      expect(find.text('Áp dụng giảm giá'), findsOneWidget);
      await tapKey(tester, 'takeaway-discount-apply');
      expect(find.text('Giảm giá · Đơn TA-001'), findsOneWidget);
      await save(tester, '10000', 'Khách thân thiết');
      await _close(tester);
      expect(api.orderDiscountPuts, hasLength(1));
      expect(_text('takeaway-amount'), '80.000đ');
    });

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final api = await _open(
        tester,
        CashierApi()..addTakeaway(),
        openDialog: true,
      );
      await save(tester, '10000', 'Khách thân thiết', confirm: false);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.orderDiscountPuts, isEmpty);
    });

    testWidgets('cash is collected for the discounted amount', (tester) async {
      final api = await _open(
        tester,
        CashierApi()..addTakeaway(),
        openDialog: true,
      );
      await save(tester, '10000', 'Khách thân thiết');
      await _close(tester);
      await payCash(tester);
      expect(api.takeawayPayPosts, hasLength(1));
      expect(api.takeawayPayPosts.single.body['amount'], 80000);
    });

    testWidgets('the QR is made for the discounted amount', (tester) async {
      final api = await _open(
        tester,
        CashierApi()..addTakeaway(),
        openDialog: true,
      );
      await save(tester, '10000', 'Khách thân thiết');
      await _close(tester);
      await payWith(tester, 'takeaway-qr');
      await tapKey(tester, 'takeaway-confirm-action');
      expect(api.takeawayQrPosts.single.amount, 80000);
    });

    testWidgets('a QR that waits hides the discount button', (tester) async {
      await _open(
        tester,
        CashierApi()
          ..addTakeaway()
          ..takeawayQr['ta-1'] = 'Pending',
      );
      expect(_on('takeaway-qr-panel'), isTrue);
      expect(_on('takeaway-discount-edit'), isFalse);
      expect(_on('takeaway-discount-apply'), isFalse);
    });

    testWidgets('after the QR is cancelled the discount is possible again', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQr['ta-1'] = 'Pending';
      await _open(tester, api);
      await tapKey(tester, 'takeaway-qr-cancel');
      await tapKey(tester, 'takeaway-qr-cancel-confirm');
      expect(_on('takeaway-discount-edit'), isTrue);
      await tapKey(tester, 'takeaway-discount-edit');
      await save(tester, '10000', 'Khách thân thiết');
      expect(api.orderDiscountPuts, hasLength(1));
    });

    testWidgets('the hệ thống refusing says why and offers no form', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQr['ta-1'] = 'Failed';
      await _open(tester, api, openDialog: true);
      expect(_on('discount-blocked'), isTrue);
      expect(
        find.text(
          'Đơn đã có thanh toán hoặc QR đang chờ. Hủy QR (nếu có) rồi mới giảm giá.',
        ),
        findsOneWidget,
      );
      expect(find.text('Lưu giảm giá'), findsNothing);
      expect(find.textContaining('chi tiết đơn'), findsOneWidget);
    });

    testWidgets('a hệ thống that cannot check payment blocks the change', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..orderDiscountBlockedWith = 'discount.payment_unknown';
      await _open(tester, api, openDialog: true);
      expect(
        find.text(
          'Chưa kiểm tra được thanh toán của đơn. Thử tải lại sau ít phút.',
        ),
        findsOneWidget,
      );
      expect(api.orderDiscountPuts, isEmpty);
    });

    testWidgets('a hệ thống without the order discount says so', (tester) async {
      final api = CashierApi()
        ..addTakeaway()
        ..orderDiscountMissing = true;
      await _open(tester, api, openDialog: true);
      expect(
        find.text(
          'Hệ thống chưa cung cấp hoặc chưa bật giảm giá thủ công. Chưa thay đổi hóa đơn.',
        ),
        findsOneWidget,
      );
      expect(find.text('Lưu giảm giá'), findsNothing);
    });

    testWidgets(
      'a lost answer is checked with the same request, never sent as a new one',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..loseNextOrderDiscountAnswer = true;
        await _open(tester, api, openDialog: true);
        await save(tester, '10000', 'Khách thân thiết');
        expect(find.textContaining('Chưa rõ kết quả lưu'), findsOneWidget);
        await tapKey(tester, 'discount-retry');
        expect(api.orderDiscountPuts, hasLength(2));
        expect(api.orderDiscountPuts[1].key, api.orderDiscountPuts[0].key);
        // One discount on the order, not two.
        expect(api.allOrders['ta-1']!['discountAmount'], 10000);
        await _close(tester);
        expect(_text('takeaway-amount'), '80.000đ');
      },
    );

    testWidgets('a paid order shows its discount but cannot change it', (
      tester,
    ) async {
      final api = CashierApi();
      api.addTakeaway(paymentStatus: 'Paid', amount: 80000)
        ..['originalAmount'] = 90000
        ..['discountAmount'] = 10000;
      await _open(tester, api);
      expect(_text('takeaway-discount'), '-10.000đ');
      expect(_text('takeaway-subtotal'), '90.000đ');
      expect(_on('takeaway-discount-edit'), isFalse);
      expect(_on('takeaway-discount-apply'), isFalse);
    });

    testWidgets('a paid order without a discount shows no discount rows', (
      tester,
    ) async {
      await _open(tester, CashierApi()..addTakeaway(paymentStatus: 'Paid'));
      expect(_on('takeaway-discount'), isFalse);
      expect(_on('takeaway-discount-edit'), isFalse);
    });

    testWidgets('payments off: no discount button', (tester) async {
      await pumpCashier(
        tester,
        api: CashierApi()..addTakeaway(),
        payments: false,
      );
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      expect(_on('takeaway-discount-edit'), isFalse);
      expect(_on('takeaway-discount-apply'), isFalse);
    });
  });
}
