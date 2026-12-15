import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'cashier_api_fake.dart';
import 'desktop_takeaway_test.dart'
    show openTakeaway, payWith, selectOrder, tapKey;

Future<(CashierApi, void)> _open(
  WidgetTester tester,
  CashierApi api, {
  bool payments = true,
}) async {
  await pumpCashier(tester, api: api, payments: payments);
  await openTakeaway(tester);
  await selectOrder(tester, 'TA-001');
  return (api, null);
}

Future<void> _createQr(WidgetTester tester) async {
  await payWith(tester, 'takeaway-qr');
  await tapKey(tester, 'takeaway-confirm-action');
}

bool _on(String key) => find.byKey(Key(key)).evaluate().isNotEmpty;

void main() {
  group('payOS QR of a takeaway or counter order', () {
    testWidgets('the Thanh toán menu offers cash, QR payOS and transfer', (
      tester,
    ) async {
      await _open(tester, CashierApi()..addTakeaway());
      await tapKey(tester, 'takeaway-pay-menu');
      expect(find.byKey(const Key('takeaway-cash')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-qr')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-transfer')), findsOneWidget);
    });

    testWidgets('a counter order gets the same menu', (tester) async {
      await _open(tester, CashierApi()..addTakeaway(counter: true));
      await tapKey(tester, 'takeaway-pay-menu');
      expect(find.byKey(const Key('takeaway-qr')), findsOneWidget);
    });

    testWidgets(
      'creating the QR draws the bank QR and holds cash and transfer back',
      (tester) async {
        final (api, _) = await _open(tester, CashierApi()..addTakeaway());
        await _createQr(tester);
        expect(api.takeawayQrPosts, hasLength(1));
        // The key is fixed per order and cashier, so a repeat finds the same QR.
        expect(api.takeawayQrPosts.single.key, startsWith('qr_'));
        expect(_on('takeaway-qr-panel'), isTrue);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(_on('takeaway-qr-bank-note'), isTrue);
        // Nothing else collects the order while the QR waits.
        expect(_on('takeaway-pay-menu'), isFalse);
        expect(api.takeawayPayPosts, isEmpty);
      },
    );

    testWidgets('no QR is drawn without a verified bank QR', (tester) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQrNoBank = true;
      await _open(tester, api);
      await _createQr(tester);
      expect(find.byType(QrImageView), findsNothing);
      expect(_on('takeaway-qr-no-bank'), isTrue);
    });

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final (api, _) = await _open(tester, CashierApi()..addTakeaway());
      await payWith(tester, 'takeaway-qr');
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.takeawayQrPosts, isEmpty);
      expect(_on('takeaway-qr-panel'), isFalse);
    });

    testWidgets('a QR the customer paid turns the order paid', (tester) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQrPaidOnQuery = true;
      await _open(tester, api);
      await _createQr(tester);
      await tapKey(tester, 'takeaway-qr-query');
      expect(_on('takeaway-qr-panel'), isFalse);
      expect(
        find.text('Hệ thống đã xác nhận khách thanh toán bằng QR.'),
        findsOne,
      );
      expect(find.text('Đã thanh toán'), findsWidgets);
      expect(_on('takeaway-pay-menu'), isFalse);
      // The app never recorded money itself.
      expect(api.takeawayPayPosts, isEmpty);
    });

    testWidgets('a waiting QR is checked on its own every few seconds', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQr['ta-1'] = 'Pending'
        ..takeawayQrPaidOnQuery = true;
      await _open(tester, api);
      expect(_on('takeaway-qr-panel'), isTrue);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(_on('takeaway-qr-panel'), isFalse);
      expect(find.text('Đã thanh toán'), findsWidgets);
    });

    testWidgets('a check that fails leaves the QR on screen', (tester) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQr['ta-1'] = 'Pending'
        ..takeawayQrQueryFails = true;
      await _open(tester, api);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(_on('takeaway-qr-panel'), isTrue);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(_on('takeaway-qr-error'), isFalse);
    });

    testWidgets(
      'cancelling the QR frees cash and transfer, and a new QR can be made',
      (tester) async {
        final api = CashierApi()..addTakeaway();
        await _open(tester, api);
        await _createQr(tester);
        await tapKey(tester, 'takeaway-qr-cancel');
        await tapKey(tester, 'takeaway-qr-cancel-confirm');
        expect(api.takeawayQr['ta-1'], 'Released');
        expect(_on('takeaway-qr-panel'), isFalse);
        // The newer Backend allows another QR, so there is nothing to explain.
        expect(_on('takeaway-qr-released'), isFalse);
        // The notice sits at the top of the detail; the small test window may have it scrolled out of sight.
        await tester.drag(find.byType(ListView).last, const Offset(0, 800));
        await tester.pump();
        expect(
          find.text(
            'Đã hủy QR payOS. Có thể tạo QR mới, hoặc thu tiền mặt / chuyển khoản.',
          ),
          findsOne,
        );
        await tapKey(tester, 'takeaway-pay-menu');
        expect(find.byKey(const Key('takeaway-cash')), findsOneWidget);
        expect(find.byKey(const Key('takeaway-transfer')), findsOneWidget);
        expect(find.byKey(const Key('takeaway-qr')), findsOneWidget);
      },
    );

    testWidgets(
      'after a cancel the QR is made again, and cash is held back for it',
      (tester) async {
        final api = CashierApi()..addTakeaway();
        await _open(tester, api);
        await _createQr(tester);
        await tapKey(tester, 'takeaway-qr-cancel');
        await tapKey(tester, 'takeaway-qr-cancel-confirm');
        await _createQr(tester);
        expect(api.takeawayQrPosts, hasLength(2));
        expect(api.takeawayQrMade['ta-1'], 2);
        expect(api.takeawayQr['ta-1'], 'Pending');
        expect(_on('takeaway-qr-panel'), isTrue);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(_on('takeaway-pay-menu'), isFalse);
        expect(api.takeawayPayPosts, isEmpty);
        // The second QR can be cancelled as well.
        await tapKey(tester, 'takeaway-qr-cancel');
        await tapKey(tester, 'takeaway-qr-cancel-confirm');
        expect(api.takeawayQr['ta-1'], 'Released');
        await tapKey(tester, 'takeaway-pay-menu');
        expect(find.byKey(const Key('takeaway-cash')), findsOneWidget);
      },
    );

    testWidgets(
      'an older hệ thống allows one QR per order: the screen says why none is offered',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..takeawayQrOnePerOrder = true;
        await _open(tester, api);
        await _createQr(tester);
        expect(_on('takeaway-qr-released'), isFalse);
        await tapKey(tester, 'takeaway-qr-cancel');
        await tapKey(tester, 'takeaway-qr-cancel-confirm');
        expect(api.takeawayQr['ta-1'], 'Released');
        expect(_on('takeaway-qr-panel'), isFalse);
        // The reason stays on the order (the notice goes away), so the missing QR button is explained.
        expect(_on('takeaway-qr-released'), isTrue);
        await tester.drag(find.byType(ListView).last, const Offset(0, 800));
        await tester.pump();
        expect(
          find.text('Đã hủy QR payOS. Có thể thu tiền mặt hoặc chuyển khoản.'),
          findsOne,
        );
        await tapKey(tester, 'takeaway-pay-menu');
        expect(find.byKey(const Key('takeaway-cash')), findsOneWidget);
        expect(find.byKey(const Key('takeaway-qr')), findsNothing);
        expect(api.takeawayQrPosts, hasLength(1));
      },
    );

    testWidgets(
      'a lost answer to the creation finds the same QR, not a new one',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..loseNextTakeawayQrCreate = true;
        await _open(tester, api);
        await _createQr(tester);
        expect(_on('takeaway-qr-error'), isTrue);
        // Result not known: nothing else collects the order meanwhile.
        expect(_on('takeaway-pay-menu'), isFalse);
        await tapKey(tester, 'takeaway-qr-refresh');
        expect(api.takeawayQrPosts, hasLength(1));
        expect(find.byType(QrImageView), findsOneWidget);
        expect(_on('takeaway-qr-error'), isFalse);
      },
    );

    testWidgets('a QR made earlier shows again when the order is opened', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQr['ta-1'] = 'Pending';
      await _open(tester, api);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(_on('takeaway-pay-menu'), isFalse);
      expect(api.takeawayQrPosts, isEmpty);
    });

    testWidgets('an expired QR says so and can be cancelled', (tester) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQr['ta-1'] = 'Pending'
        ..takeawayQrExpired = true;
      await _open(tester, api);
      expect(_on('takeaway-qr-expired'), isTrue);
      expect(find.byType(QrImageView), findsNothing);
      expect(_on('takeaway-qr-cancel'), isTrue);
    });

    testWidgets('a QR payOS reported as failed does not hold the order', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..takeawayQr['ta-1'] = 'Failed';
      await _open(tester, api);
      expect(_on('takeaway-qr-failed'), isTrue);
      expect(_on('takeaway-qr-cancel'), isFalse);
      await tapKey(tester, 'takeaway-pay-menu');
      expect(find.byKey(const Key('takeaway-cash')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-qr')), findsNothing);
    });

    testWidgets('without the payOS channel the menu has no QR entry', (
      tester,
    ) async {
      await _open(
        tester,
        CashierApi()
          ..addTakeaway()
          ..takeawayQrOff = true,
      );
      await tapKey(tester, 'takeaway-pay-menu');
      expect(find.byKey(const Key('takeaway-cash')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-transfer')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-qr')), findsNothing);
    });

    testWidgets('a hệ thống without the QR contract leaves cash and transfer', (
      tester,
    ) async {
      await _open(
        tester,
        CashierApi()
          ..addTakeaway()
          ..takeawayQrMissing = true,
      );
      await tapKey(tester, 'takeaway-pay-menu');
      expect(find.byKey(const Key('takeaway-cash')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-qr')), findsNothing);
      expect(_on('takeaway-qr-panel'), isFalse);
    });

    testWidgets('a paid order has no menu and no QR panel', (tester) async {
      await _open(tester, CashierApi()..addTakeaway(paymentStatus: 'Paid'));
      expect(_on('takeaway-pay-menu'), isFalse);
      expect(_on('takeaway-qr-panel'), isFalse);
    });

    testWidgets('payments off: no menu', (tester) async {
      await _open(tester, CashierApi()..addTakeaway(), payments: false);
      expect(_on('takeaway-pay-menu'), isFalse);
    });
  });
}
