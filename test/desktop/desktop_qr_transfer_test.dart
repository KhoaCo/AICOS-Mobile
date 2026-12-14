import 'package:aicos_mobile/desktop/recovery_journal.dart';
import 'package:aicos_mobile/widgets/billing/payment_checkout_qr.dart';
import 'package:qr_flutter/qr_flutter.dart';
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

Future<void> tapKey(WidgetTester tester, String key) async {
  if (payMenuItems.contains(key)) await openPayMenu(tester);
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

Finder qrOf(String data) => find.byWidgetPredicate(
  (w) => w is PaymentCheckoutQr && w.data == data,
  description: 'QR $data',
);

Future<void> transfer(
  WidgetTester tester, {
  String? received,
  bool tick = true,
}) async {
  await openTable(tester, 'S01');
  await tapKey(tester, 'cashier-collect-transfer');
  if (received != null) {
    await tester.enterText(
      find.byKey(const Key('transfer-received')),
      received,
    );
    await tester.pump();
  }
  if (tick) {
    await tester.tap(find.byKey(const Key('transfer-seen')));
    await tester.pump();
  }
}

Future<void> confirmTransfer(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('transfer-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> createQr(WidgetTester tester) async {
  await openTable(tester, 'S01');
  await tapKey(tester, 'cashier-create-qr');
  await tester.tap(find.byKey(const Key('create-qr-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('bank transfer', () {
    testWidgets(
      'the cashier sees the amount and the branch QR, ticks "money arrived", and one command is sent; no shift check',
      (tester) async {
        final (api, _) = await pumpCashier(tester, payments: true);
        await transfer(tester, tick: false);
        expect(find.byKey(const Key('transfer-total')), findsOneWidget);
        expect(find.text('90.000đ'), findsWidgets);
        // The fixed bank QR of the branch, with the content the customer must type.
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is QrImageView &&
                w.semanticsLabel == 'QR tài khoản nhận tiền của chi nhánh',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('transfer-content')), findsOneWidget);
        expect(api.transferPosts, isEmpty);
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('transfer-confirm')))
              .onPressed,
          isNull,
          reason: 'not until the cashier ticks that the money arrived',
        );
        await tester.tap(find.byKey(const Key('transfer-seen')));
        await tester.pump();
        await confirmTransfer(tester);

        expect(api.transferPosts, hasLength(1));
        final post = api.transferPosts.single;
        expect(post.key, isNotEmpty);
        expect(post.body['sessionId'], 's1');
        expect(post.body['confirmReceived'], true);
        expect(post.body['amountTendered'], 90000);
        expect(post.body['fingerprint'], hasLength(64));
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
        expect(find.textContaining('Chuyển khoản'), findsWidgets);
        expect(
          api.reads.any((r) => r.contains('cash-precheck')),
          isFalse,
          reason: 'a transfer has no cash drawer',
        );
      },
    );

    testWidgets('an amount that does not cover the bill cannot be confirmed', (
      tester,
    ) async {
      final (api, _) = await pumpCashier(tester, payments: true);
      await transfer(tester, received: '50000');
      expect(find.textContaining('còn thiếu 40.000đ'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('transfer-confirm')))
            .onPressed,
        isNull,
      );
      expect(api.transferPosts, isEmpty);
    });

    testWidgets('without a branch QR the dialog says so and still works', (
      tester,
    ) async {
      final api = CashierApi()..transferQrAvailable = false;
      await pumpCashier(tester, api: api, payments: true);
      await transfer(tester);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.textContaining('Chưa có QR tài khoản'), findsOneWidget);
      await confirmTransfer(tester);
      expect(api.transferPosts, hasLength(1));
    });

    testWidgets('backing out sends nothing', (tester) async {
      final (api, _) = await pumpCashier(tester, payments: true);
      await transfer(tester);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.transferPosts, isEmpty);
    });

    testWidgets(
      'a bill that changed while the dialog was open is not confirmed',
      (tester) async {
        final (api, _) = await pumpCashier(tester, payments: true);
        await transfer(tester);
        api.billVersion = 1;
        await confirmTransfer(tester);
        expect(api.transferPosts, isEmpty);
        expect(find.textContaining('vừa thay đổi'), findsOneWidget);
      },
    );

    testWidgets(
      'a lost answer blocks every other payment; resending uses the same key and records the transfer once',
      (tester) async {
        final api = CashierApi()..loseNextTransferAnswer = true;
        await pumpCashier(tester, api: api, payments: true);
        await transfer(tester);
        await confirmTransfer(tester);
        expect(find.byKey(const Key('payment-uncertain')), findsOneWidget);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(find.byKey(const Key('cashier-create-qr')), findsNothing);
        expect(
          find.textContaining('Xác nhận chuyển khoản bàn S01'),
          findsWidgets,
        );

        await tapKey(tester, 'payment-retry');
        expect(api.transferPosts, hasLength(2));
        expect(api.transferPosts[1].key, api.transferPosts[0].key);
        expect(api.transferPosts[1].body, api.transferPosts[0].body);
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
      },
    );

    testWidgets(
      'after a lost answer "check the bill" lets the hệ thống say it was paid',
      (tester) async {
        final api = CashierApi()..loseNextTransferAnswer = true;
        await pumpCashier(tester, api: api, payments: true);
        await transfer(tester);
        await confirmTransfer(tester);
        await tapKey(tester, 'payment-check');
        expect(api.transferPosts, hasLength(1));
        expect(find.byKey(const Key('payment-uncertain')), findsNothing);
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
      },
    );

    testWidgets('a transfer that cannot be written down is not sent', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore()..failWrites = true;
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        journal: RecoveryJournal(disk),
      );
      await transfer(tester);
      await confirmTransfer(tester);
      expect(api.transferPosts, isEmpty);
      expect(find.textContaining('Không ghi được sổ khôi phục'), findsWidgets);
    });

    testWidgets(
      'across a restart: listed, checked against the hệ thống, never sent by itself',
      (tester) async {
        final api = CashierApi()..dropNextTransferBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await transfer(tester);
        await confirmTransfer(tester);
        expect(api.s1Paid, isFalse);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        expect(
          api.transferPosts,
          hasLength(1),
          reason: 'opening sends nothing',
        );
        expect(
          find.textContaining('Xác nhận chuyển khoản bàn S01'),
          findsWidgets,
        );
        await tapKey(tester, 'recovery-check-0');
        expect(find.textContaining('chưa thấy giao dịch'), findsOneWidget);
        await tapKey(tester, 'recovery-resend-0');
        expect(api.transferPosts, hasLength(2));
        expect(api.transferPosts[1].key, api.transferPosts[0].key);
        expect(api.s1Paid, isTrue);
      },
    );
  });

  group('payOS QR', () {
    testWidgets('the QR button exists only when the hệ thống has a QR channel', (
      tester,
    ) async {
      final api = CashierApi()..qrAvailable = false;
      await pumpCashier(tester, api: api, payments: true);
      await openTable(tester, 'S01');
      expect(find.byKey(const Key('cashier-pay-menu')), findsOneWidget);
      await openPayMenu(tester);
      expect(find.byKey(const Key('cashier-collect-cash')), findsOneWidget);
      expect(find.byKey(const Key('cashier-create-qr')), findsNothing);
    });

    testWidgets(
      'creating a QR asks first, sends the provider the hệ thống named, then shows the hệ thống\'s bank QR and blocks other payments',
      (tester) async {
        final (api, _) = await pumpCashier(tester, payments: true);
        await openTable(tester, 'S01');
        await tapKey(tester, 'cashier-create-qr');
        expect(find.text('Tạo QR payOS?'), findsOneWidget);
        expect(api.qrPosts, isEmpty);
        await tester.tap(find.byKey(const Key('create-qr-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();

        expect(api.qrPosts, hasLength(1));
        expect(api.qrPosts.single.key, isNotEmpty);
        expect(api.qrPosts.single.body['providerCode'], 'PayOS');
        expect(api.qrPosts.single.body['sessionId'], 's1');
        expect(find.byKey(const Key('qr-pending')), findsOneWidget);
        // The bank QR the Backend returned, drawn as such.
        expect(qrOf(dynamicQr(90000)), findsOneWidget);
        expect(find.byKey(const Key('qr-bank-note')), findsOneWidget);
        expect(find.byKey(const Key('qr-expiry')), findsOneWidget);
        // While a QR waits, the other ways to pay are not offered.
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(find.byKey(const Key('cashier-create-qr')), findsNothing);
        // Nothing marks the bill paid but the Backend.
        expect(find.byKey(const Key('payment-paid')), findsNothing);
      },
    );

    testWidgets('a payment page link is never drawn as a bank QR', (
      tester,
    ) async {
      final api = CashierApi()
        ..qrState = 'PENDING'
        ..omitBankQr = true;
      await pumpCashier(tester, api: api, payments: true);
      await openTable(tester, 'S01');
      expect(find.byKey(const Key('qr-no-bank')), findsOneWidget);
      expect(find.byType(PaymentCheckoutQr), findsNothing);
    });

    testWidgets(
      'a payOS QR that failed before it had any link: no refused buttons, the screen says why',
      (tester) async {
        final api = CashierApi()..qrState = 'FAILED';
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        // The Backend refuses every method while that attempt exists (409 payment.online_pending), so no pay button is offered.
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(
          find.textContaining('Lần tạo QR payOS trước bị lỗi'),
          findsOneWidget,
        );
      },
    );
    testWidgets(
      'an expired QR is not drawn, says so, and still holds the bill until cancelled',
      (tester) async {
        final api = CashierApi()
          ..qrState = 'PENDING'
          ..qrExpired = true;
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        expect(find.byKey(const Key('qr-expired')), findsOneWidget);
        expect(find.byType(PaymentCheckoutQr), findsNothing);
        expect(find.byKey(const Key('qr-cancel')), findsOneWidget);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
      },
    );

    testWidgets(
      'the test provider is labelled as test money and draws no bank QR',
      (tester) async {
        final api = CashierApi()
          ..mockProvider = true
          ..qrState = 'PENDING';
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        expect(find.textContaining('QR thử nghiệm'), findsOneWidget);
        expect(find.byType(PaymentCheckoutQr), findsNothing);
        expect(find.byKey(const Key('qr-query')), findsNothing);
      },
    );

    testWidgets(
      'the screen asks the hệ thống every few seconds and shows "paid" only when the hệ thống says so',
      (tester) async {
        final api = CashierApi()..qrState = 'PENDING';
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        expect(api.queryPosts, isNotEmpty);
        expect(find.byKey(const Key('payment-paid')), findsNothing);

        api.payosPaidOnQuery = true;
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
        expect(find.byKey(const Key('qr-pending')), findsNothing);
        expect(
          find.textContaining('Hệ thống đã xác nhận khách thanh toán bằng QR'),
          findsOneWidget,
        );
      },
    );

    testWidgets('leaving the table stops asking', (tester) async {
      final api = CashierApi()..qrState = 'PENDING';
      await pumpCashier(tester, api: api, payments: true);
      await openTable(tester, 'S01');
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      await tapTable(tester, const Key('cashier-table-S02'));
      await settle(tester);
      final before = api.queryPosts.length;
      await tester.pump(const Duration(seconds: 20));
      await settle(tester);
      expect(api.queryPosts.length, before);
    });

    testWidgets(
      '"reconcile with payOS" asks once and reports what payOS knows',
      (tester) async {
        final api = CashierApi()..qrState = 'PENDING';
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await tapKey(tester, 'qr-query');
        expect(api.queryPosts, hasLength(1));
        expect(
          find.textContaining('payOS chưa ghi nhận thanh toán'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('qr-pending')), findsOneWidget);
      },
    );

    testWidgets(
      'cancelling asks first; afterwards the other ways to pay come back',
      (tester) async {
        final api = CashierApi()..qrState = 'PENDING';
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await tapKey(tester, 'qr-cancel');
        expect(find.text('Hủy QR payOS?'), findsOneWidget);
        await tester.tap(find.text('Giữ QR'));
        await tester.pumpAndSettle();
        expect(api.cancelPosts, isEmpty);

        await tapKey(tester, 'qr-cancel');
        await tester.tap(find.byKey(const Key('cancel-qr-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.cancelPosts, hasLength(1));
        expect(find.byKey(const Key('qr-pending')), findsNothing);
        expect(find.byKey(const Key('cashier-pay-menu')), findsOneWidget);
      },
    );

    testWidgets(
      'payOS refusing the cancel (money arrived) keeps the QR and says why',
      (tester) async {
        final api = CashierApi()
          ..qrState = 'PENDING'
          ..cancelRefuseCode = 'payment.payos_paid';
        await pumpCashier(tester, api: api, payments: true);
        await openTable(tester, 'S01');
        await tapKey(tester, 'qr-cancel');
        await tester.tap(find.byKey(const Key('cancel-qr-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('payOS ghi nhận đã có tiền'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('qr-pending')), findsOneWidget);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
      },
    );

    testWidgets(
      'a lost answer on "create QR": no second QR; the hệ thống\'s pending QR settles it',
      (tester) async {
        final api = CashierApi()..loseNextQrAnswer = true;
        await pumpCashier(tester, api: api, payments: true);
        await createQr(tester);
        expect(api.qrPosts, hasLength(1));
        expect(api.qrState, 'PENDING'); // the hệ thống did create it
        expect(find.byKey(const Key('payment-uncertain')), findsOneWidget);
        expect(find.byKey(const Key('cashier-create-qr')), findsNothing);

        await tapKey(tester, 'payment-check');
        expect(api.qrPosts, hasLength(1), reason: 'checking sends no command');
        expect(find.byKey(const Key('payment-uncertain')), findsNothing);
        expect(find.byKey(const Key('qr-pending')), findsOneWidget);
        expect(qrOf(dynamicQr(90000)), findsOneWidget);
      },
    );

    testWidgets(
      'a "create QR" that never arrived is resent verbatim after a restart',
      (tester) async {
        final api = CashierApi()..dropNextQrBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await createQr(tester);
        expect(api.qrState, isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        expect(api.qrPosts, hasLength(1));
        expect(find.textContaining('Tạo QR thanh toán bàn S01'), findsWidgets);
        await tapKey(tester, 'recovery-check-0');
        expect(find.textContaining('chưa thấy giao dịch'), findsOneWidget);
        await tapKey(tester, 'recovery-resend-0');
        expect(api.qrPosts, hasLength(2));
        expect(api.qrPosts[1].key, api.qrPosts[0].key);
        expect(api.qrPosts[1].body, api.qrPosts[0].body);
        expect(api.qrState, 'PENDING');
      },
    );

    testWidgets('a QR that cannot be written down is not requested', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore()..failWrites = true;
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        journal: RecoveryJournal(disk),
      );
      await createQr(tester);
      expect(api.qrPosts, isEmpty);
    });

    for (final entry in {
      '640x480': const Size(640, 480),
      '1024x768': const Size(1024, 768),
      '1366x768': const Size(1366, 768),
    }.entries) {
      testWidgets(
        'the QR panel and the transfer dialog fit at ${entry.key} @1.6x',
        (tester) async {
          final api = CashierApi()..qrState = 'PENDING';
          await pumpCashier(
            tester,
            api: api,
            payments: true,
            size: entry.value,
            textScale: 1.6,
          );
          await openTable(tester, 'S01');
          expect(tester.takeException(), isNull);
          // In a short window the QR panel is a scroll away in the detail list.
          await tester.dragUntilVisible(
            find.byKey(const Key('qr-pending')),
            find.byType(ListView).last,
            const Offset(0, -150),
          );
          expect(find.byKey(const Key('qr-pending')), findsOneWidget);
          expect(tester.takeException(), isNull);
          // Release the QR on the fake, then open the transfer dialog on the same screen.
          api.qrState = null;
          await tester.tap(find.byKey(const Key('cashier-refresh')));
          await settle(tester);
          await tapKey(tester, 'cashier-collect-transfer');
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('transfer-confirm')), findsOneWidget);
        },
      );
    }
  });
}
