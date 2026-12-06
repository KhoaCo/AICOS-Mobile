import 'package:aicos_mobile/desktop/desktop_takeaway_controller.dart'
    show counterNote, pickupNameFromNote;
import 'package:aicos_mobile/desktop/recovery_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show setWindow, windowSizes;

Future<void> openTakeaway(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-takeaway')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-takeaway')));
  await settle(tester);
  await tester.pumpAndSettle();
}

/// Scrolls the list in front (a lazily built ListView) until [target] has been built.
Future<void> reveal(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 30 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -80));
    await tester.pump();
  }
}

Future<void> selectOrder(WidgetTester tester, String code) async {
  final row = find.byKey(Key('takeaway-row-$code'));
  await reveal(tester, row);
  await tester.ensureVisible(row);
  await tester.pump();
  await tester.tap(row);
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

/// Cash flow: open the dialog, enter what the customer handed over, tick "received", confirm.
Future<void> payCash(WidgetTester tester, {String? tendered}) async {
  await tapKey(tester, 'takeaway-cash');
  if (tendered != null) {
    await tester.enterText(find.byKey(const Key('cash-tendered')), tendered);
    await tester.pump();
  }
  await tester.ensureVisible(find.byKey(const Key('cash-received')));
  await tester.tap(find.byKey(const Key('cash-received')));
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('cash-confirm')));
  await tester.tap(find.byKey(const Key('cash-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> payTransfer(WidgetTester tester) async {
  await tapKey(tester, 'takeaway-transfer');
  await tester.tap(find.byKey(const Key('transfer-seen')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('transfer-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> deliver(WidgetTester tester) async {
  await tapKey(tester, 'takeaway-deliver');
  await tester.tap(find.byKey(const Key('takeaway-confirm-action')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> restart(
  WidgetTester tester,
  CashierApi api,
  MemoryJournalStore disk,
) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await pumpCashier(
    tester,
    api: api,
    payments: true,
    journal: RecoveryJournal(disk),
  );
}

Future<void> startTakeawayOrder(WidgetTester tester) async {
  await openTakeaway(tester);
  await tester.tap(find.byKey(const Key('takeaway-new')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> addProduct(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(Key('pos-product-$id')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Thêm vào giỏ'));
  await tester.pumpAndSettle();
}

Future<void> sendOrder(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('order-send')));
  await tester.pumpAndSettle();
  // The cart button is called the same; the confirmation is the one inside the dialog.
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Lưu đơn'),
    ),
  );
  await settle(tester);
}

void main() {
  group('list and detail (reads only)', () {
    testWidgets(
      'the table lists the orders with their state, the chips count them and narrow the table; nothing is written',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway(id: 'ta-1', code: 'TA-001', name: 'Minh')
          ..addTakeaway(
            id: 'ta-2',
            code: 'TA-002',
            name: 'Lan',
            status: 'Preparing',
          )
          ..addTakeaway(
            id: 'ta-3',
            code: 'TA-003',
            name: 'Hùng',
            status: 'Completed',
            paymentStatus: 'Paid',
            delivered: true,
          );
        await pumpCashier(tester, api: api);
        await openTakeaway(tester);

        for (final code in ['TA-001', 'TA-002', 'TA-003']) {
          expect(find.byKey(Key('takeaway-row-$code')), findsOneWidget);
        }
        expect(find.text('Tất cả (3)'), findsOneWidget);
        // A takeaway order not paid yet waits for its money; the finished one is done.
        expect(find.text('Chờ thanh toán (2)'), findsOneWidget);
        expect(find.text('Mang đi (3)'), findsOneWidget);
        expect(find.text('Hiển thị 1–3 / 3 đơn hàng'), findsOneWidget);

        await tester.tap(find.byKey(const Key('work-filter-unpaid')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('takeaway-row-TA-003')), findsNothing);
        expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
        expect(find.text('Hiển thị 1–2 / 2 đơn hàng'), findsOneWidget);
        // All the orders of the branch are read, not only takeaway ones.
        expect(
          api.reads.any(
            (r) => r.contains('orders/?') && !r.contains('type=Takeaway'),
          ),
          isTrue,
        );
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('an empty list says so', (tester) async {
      await pumpCashier(tester);
      await openTakeaway(tester);
      expect(find.byKey(const Key('takeaway-empty')), findsOneWidget);
    });

    testWidgets('a failed read shows the error and can be retried', (
      tester,
    ) async {
      final api = CashierApi()..ordersListFails = true;
      await pumpCashier(tester, api: api);
      await openTakeaway(tester);
      expect(find.text('Chưa tải được đơn hàng'), findsOneWidget);
      api
        ..ordersListFails = false
        ..addTakeaway();
      await tester.tap(find.text('Thử lại'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
    });

    testWidgets(
      'detail shows the items, the amount and what the Backend says about the payment; payments off hides the money buttons but not the hand-over',
      (tester) async {
        final api = CashierApi()..addTakeaway();
        await pumpCashier(tester, api: api);
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');

        expect(find.text('Đơn TA-001'), findsOneWidget);
        expect(find.text('2 × Phin Sữa Đá'), findsOneWidget);
        expect(find.byKey(const Key('takeaway-amount')), findsOneWidget);
        expect(find.text('Chưa đủ thanh toán được ghi nhận'), findsOneWidget);
        expect(find.byKey(const Key('takeaway-payments-off')), findsOneWidget);
        expect(find.byKey(const Key('takeaway-cash')), findsNothing);
        expect(find.byKey(const Key('takeaway-transfer')), findsNothing);
        expect(find.byKey(const Key('takeaway-deliver')), findsOneWidget);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets(
      'a settlement the Backend does not have does not hide the order',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..settlementMissing = true;
        await pumpCashier(tester, api: api);
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        expect(find.text('Đơn TA-001'), findsOneWidget);
        expect(find.byKey(const Key('takeaway-settlement')), findsNothing);
      },
    );
  });

  group('creating a takeaway order', () {
    testWidgets(
      'name and a drink are needed; the order is saved once as Takeaway with no table, then shows in the list',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        await startTakeawayOrder(tester);
        expect(
          find.text('Đơn mang về · tên khách không bắt buộc'),
          findsOneWidget,
        );
        // The menu is open without a table.
        await addProduct(tester, 'prod-1');
        // No name needed: it can be sent as it is (the next test sends one with a name).
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('order-send')))
              .onPressed,
          isNotNull,
        );
        await tester.enterText(
          find.byKey(const Key('takeaway-name')),
          '  Lan ',
        );
        await tester.pump();
        await sendOrder(tester);

        expect(api.orderPosts, hasLength(1));
        final post = api.orderPosts.single;
        expect(post.key, isNotEmpty);
        expect(post.body['type'], 'Takeaway');
        expect(post.body['tableId'], isNull);
        expect(post.body['tableNumber'], isNull);
        expect(post.body.containsKey('expectedSessionId'), isFalse);
        expect(post.body['note'], 'Tên nhận hàng: Lan');
        expect((post.body['items'] as List).single['productId'], 'prod-1');
        expect(
          find.textContaining('Backend đã lưu đơn mang về ORD-NEW1'),
          findsOneWidget,
        );
        // The name is cleared for the next customer; the cart is empty.
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('takeaway-name')))
              .controller!
              .text,
          isEmpty,
        );

        await tester.ensureVisible(
          find.byKey(const Key('cashier-tab-takeaway')),
        );

        await tester.pump();

        await tester.tap(find.byKey(const Key('cashier-tab-takeaway')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('takeaway-row-ORD-NEW1')), findsOneWidget);
      },
    );

    testWidgets('a name longer than 60 characters cannot be sent', (
      tester,
    ) async {
      await pumpCashier(tester);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await tester.enterText(find.byKey(const Key('takeaway-name')), 'x' * 61);
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('order-send')))
            .onPressed,
        isNull,
      );
      expect(find.text('Tên nhận hàng tối đa 60 ký tự.'), findsOneWidget);
    });

    testWidgets('a takeaway order with no name is sent without a note', (
      tester,
    ) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await startTakeawayOrder(tester);
      await addProduct(tester, 'prod-1');
      await sendOrder(tester);

      final post = api.orderPosts.single;
      expect(post.body['type'], 'Takeaway');
      expect(post.body['note'], isNull);
      expect(
        find.textContaining('Backend đã lưu đơn mang về ORD-NEW1'),
        findsOneWidget,
      );
    });

    testWidgets(
      'a lost answer locks the cart; resending carries the same key and body and saves one order',
      (tester) async {
        final api = CashierApi()..loseNextOrderAnswer = true;
        await pumpCashier(tester, api: api);
        await startTakeawayOrder(tester);
        await addProduct(tester, 'prod-1');
        await tester.enterText(find.byKey(const Key('takeaway-name')), 'Lan');
        await tester.pump();
        await sendOrder(tester);

        expect(find.byKey(const Key('order-uncertain')), findsOneWidget);
        expect(api.orders, hasLength(1));
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('takeaway-name')))
              .enabled,
          isFalse,
        );
        // "Check" points to the takeaway list, not a table.
        expect(find.text('Mở danh sách mang về'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('order-retry')));

        await tester.pump();

        await tester.tap(find.byKey(const Key('order-retry')));
        await settle(tester);
        expect(api.orderPosts, hasLength(2));
        expect(api.orderPosts[1].key, api.orderPosts[0].key);
        expect(api.orderPosts[1].body, api.orderPosts[0].body);
        expect(api.orders, hasLength(1));
        expect(find.byKey(const Key('order-uncertain')), findsNothing);
      },
    );

    testWidgets(
      'across a restart a takeaway order that got no answer is listed, sent verbatim on request, and saved once',
      (tester) async {
        final api = CashierApi()..dropNextOrderBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await startTakeawayOrder(tester);
        await addProduct(tester, 'prod-1');
        await tester.enterText(find.byKey(const Key('takeaway-name')), 'Lan');
        await tester.pump();
        await sendOrder(tester);
        expect(api.orders, isEmpty);
        expect(disk.text, contains('Takeaway'));

        await restart(tester, api, disk);
        expect(
          api.orderPosts,
          hasLength(1),
        ); // nothing was sent by opening the app
        expect(find.byKey(const Key('recovery-banner')), findsOneWidget);
        expect(find.textContaining('Đơn mang về Lan'), findsWidgets);
        expect(find.text('Mở danh sách mang về'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('recovery-resend-0')));
        await tester.tap(find.byKey(const Key('recovery-resend-0')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.orderPosts, hasLength(2));
        expect(api.orderPosts[1].key, api.orderPosts[0].key);
        expect(api.orderPosts[1].body, api.orderPosts[0].body);
        expect(api.orders, hasLength(1));
        expect(api.orderPosts[1].body['type'], 'Takeaway');
        expect(find.byKey(const Key('recovery-resend-0')), findsNothing);
      },
    );

    testWidgets(
      'while a takeaway order has no answer, a second one cannot be started after a restart',
      (tester) async {
        final api = CashierApi()..dropNextOrderBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await startTakeawayOrder(tester);
        await addProduct(tester, 'prod-1');
        await tester.enterText(find.byKey(const Key('takeaway-name')), 'Lan');
        await tester.pump();
        await sendOrder(tester);

        await restart(tester, api, disk);
        await openTakeaway(tester);
        await tester.tap(find.byKey(const Key('takeaway-new')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Còn một đơn mang về chưa xác minh'),
          findsOneWidget,
        );
        expect(
          find.text('Đơn mang về · tên khách không bắt buộc'),
          findsNothing,
        );
      },
    );

    Future<void> startCounterOrder(WidgetTester tester) async {
      await openTakeaway(tester);
      await tester.tap(find.byKey(const Key('takeaway-new-counter')));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    testWidgets(
      '"Tạo đơn tại quầy" is its own kind of order: it says so, and a name is not needed',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        await startCounterOrder(tester);
        expect(
          find.text('Đơn tại quầy · tên khách không bắt buộc'),
          findsOneWidget,
        );
        expect(
          find.text('Đơn mang về · tên khách không bắt buộc'),
          findsNothing,
        );
        // Nothing on the page still calls it a takeaway order: the state chip and the table box say "Tại quầy".
        expect(find.text('Mang về'), findsNothing);
        expect(find.text('Đơn mang về'), findsNothing);
        expect(find.text('Tại quầy'), findsWidgets);
        expect(find.text('Bàn mang về'), findsNothing);
        expect(find.text('Tên khách (không bắt buộc)'), findsOneWidget);
        await addProduct(tester, 'prod-1');
        // No name, and it can still be sent.
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('order-send')))
              .onPressed,
          isNotNull,
        );
        await sendOrder(tester);
        final post = api.orderPosts.single;
        expect(post.body['type'], 'Takeaway');
        expect(post.body['tableId'], isNull);
        expect(post.body['note'], 'Đơn tại quầy');
        expect(
          find.textContaining('Backend đã lưu đơn tại quầy ORD-NEW1'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'a counter order with a name carries it, in the form the list reads',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        await startCounterOrder(tester);
        await addProduct(tester, 'prod-1');
        await tester.enterText(find.byKey(const Key('takeaway-name')), 'Lan');
        await tester.pump();
        await sendOrder(tester);
        final note = api.orderPosts.single.body['note'] as String;
        expect(note, 'Đơn tại quầy\nTên nhận hàng: Lan');
        expect(pickupNameFromNote(note), 'Lan');
      },
    );

    testWidgets(
      'switching from a counter order to a takeaway order keeps the cart and sends with no name',
      (tester) async {
        await pumpCashier(tester);
        await startCounterOrder(tester);
        await addProduct(tester, 'prod-1');
        await tester.tap(find.byKey(const Key('cashier-tab-takeaway')));
        await settle(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('takeaway-new')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(
          find.text('Đơn mang về · tên khách không bắt buộc'),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('order-send')))
              .onPressed,
          isNotNull,
        );
      },
    );

    test('the name shown for an order is read from its note', () {
      expect(pickupNameFromNote('Tên nhận hàng: Minh'), 'Minh');
      expect(pickupNameFromNote('Đơn tại quầy'), 'Tại quầy');
      expect(pickupNameFromNote('Đơn tại quầy\nTên nhận hàng: Lan'), 'Lan');
      expect(pickupNameFromNote('Số khách thông báo: 2'), isNull);
      expect(pickupNameFromNote(null), isNull);
      expect(counterNote(''), 'Đơn tại quầy');
    });

    testWidgets('a cart for a table is only dropped after the cashier agrees', (
      tester,
    ) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-tab-tables')));
      await settle(tester);
      await tapTable(tester, const Key('cashier-table-S03'));
      await settle(tester);
      await tester.tap(find.byKey(const Key('cashier-start-order')));
      await settle(tester);
      await addProduct(tester, 'prod-1');

      await openTakeaway(tester);
      await tester.tap(find.byKey(const Key('takeaway-new')));
      await tester.pumpAndSettle();
      expect(find.text('Chuyển sang đơn mang về?'), findsOneWidget);
      await tester.tap(find.text('Giữ giỏ'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('cashier-tab-order')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-tab-order')));
      await settle(tester);
      expect(find.textContaining('Bàn S03 · Phiên'), findsOneWidget);

      await openTakeaway(tester);
      await tester.tap(find.byKey(const Key('takeaway-new')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa giỏ, tạo đơn mang về'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(
        find.text('Đơn mang về · tên khách không bắt buộc'),
        findsOneWidget,
      );
    });
  });

  group('cash and transfer for one order', () {
    testWidgets(
      'cash is recorded once with a key and the order body; change is shown; then the order is paid and can be handed over',
      (tester) async {
        final api = CashierApi()..addTakeaway();
        await pumpCashier(tester, api: api, payments: true);
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester, tendered: '100000');

        expect(api.takeawayPayPosts, hasLength(1));
        final post = api.takeawayPayPosts.single;
        expect(post.path, endsWith('/payments/transactions/cash'));
        expect(post.key, isNotEmpty);
        expect(post.body, {
          'orderId': 'ta-1',
          'branchId': 'branch-id',
          'amount': 90000,
          'amountTendered': 100000,
        });
        expect(
          find.text(
            'Backend đã ghi nhận thu tiền mặt 90.000đ, tiền thối 10.000đ.',
          ),
          findsOneWidget,
        );
        // What is shown is what the Backend now says.
        expect(api.allOrders['ta-1']!['paymentStatus'], 'Paid');
        expect(find.byKey(const Key('takeaway-cash')), findsNothing);
        expect(find.byKey(const Key('takeaway-transfer')), findsNothing);
        expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
        expect(find.textContaining('đã ghi nhận 90.000đ'), findsOneWidget);

        await deliver(tester);
        expect(api.deliverPosts, ['ta-1']);
        expect(
          find.textContaining('Backend đã ghi nhận giao món'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('takeaway-deliver')), findsNothing);
        expect(find.textContaining('Giao lúc'), findsOneWidget);
      },
    );

    testWidgets(
      'cash needs an open shift: without one nothing is recorded and the cashier is told',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..precheckAllowed = false;
        await pumpCashier(tester, api: api, payments: true);
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester);
        expect(api.takeawayPayPosts, isEmpty);
        expect(find.textContaining('Cần mở ca thu ngân'), findsOneWidget);
        expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
      },
    );

    testWidgets(
      'a bank transfer goes to the transfer endpoint and does not need the shift check',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..precheckAllowed = false;
        await pumpCashier(tester, api: api, payments: true);
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payTransfer(tester);

        expect(api.takeawayPayPosts, hasLength(1));
        expect(
          api.takeawayPayPosts.single.path,
          endsWith('/payments/transactions/transfer'),
        );
        expect(api.takeawayPayPosts.single.body['amountTendered'], 90000);
        expect(api.reads.any((r) => r.contains('cash-precheck')), isFalse);
        expect(
          find.text('Backend đã ghi nhận chuyển khoản 90.000đ.'),
          findsOneWidget,
        );
        expect(api.allOrders['ta-1']!['paymentStatus'], 'Paid');
      },
    );

    testWidgets('if the amount changed since it was shown, nothing is sent', (
      tester,
    ) async {
      final api = CashierApi()..addTakeaway();
      await pumpCashier(tester, api: api, payments: true);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      api.allOrders['ta-1']!['finalAmount'] = 95000;
      await payCash(tester);
      expect(api.takeawayPayPosts, isEmpty);
      expect(
        find.textContaining('Số tiền của đơn vừa thay đổi'),
        findsOneWidget,
      );
    });

    testWidgets('an order that is already paid cannot be charged again', (
      tester,
    ) async {
      final api = CashierApi()..addTakeaway();
      await pumpCashier(tester, api: api, payments: true);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      // Someone else recorded it while this screen was open.
      api.allOrders['ta-1']!['paymentStatus'] = 'Paid';
      await payCash(tester);
      expect(api.takeawayPayPosts, isEmpty);
    });

    testWidgets(
      'a definite refusal (409) leaves nothing pending and says why',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..refuseNextTakeawayPayWith = 409;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester);
        expect(api.takeawayPayPosts, hasLength(1));
        expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
        expect(find.textContaining('đã thay đổi'), findsOneWidget);
        expect(disk.text, isNot(contains(api.takeawayPayPosts.single.key!)));
        // The cashier can try again with a new request.
        await payCash(tester);
        expect(api.takeawayPayPosts, hasLength(2));
        expect(api.takeawayPayPosts[1].key, isNot(api.takeawayPayPosts[0].key));
      },
    );

    testWidgets(
      'a transfer refused because the branch has no transfer channel is a clear "not recorded", nothing stays pending',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..transferChannelOff = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payTransfer(tester);
        expect(api.takeawayPayPosts, hasLength(1));
        expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
        expect(find.textContaining('chưa bật kênh'), findsOneWidget);
        expect(disk.text, isNot(contains(api.takeawayPayPosts.single.key!)));
      },
    );

    testWidgets(
      'a lost answer: the request is on disk, the order is locked against a second charge, and "check" settles it without a new payment',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..loseNextTakeawayPayAnswer = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester);

        expect(find.byKey(const Key('takeaway-uncertain')), findsOneWidget);
        expect(api.takeawayPayPosts, hasLength(1));
        final key = api.takeawayPayPosts.single.key!;
        expect(disk.text, contains(key));
        expect(disk.text, isNot(contains('test-access')));
        // No second charge can be started.
        expect(find.byKey(const Key('takeaway-cash')), findsNothing);
        expect(find.byKey(const Key('takeaway-transfer')), findsNothing);

        await tapKey(tester, 'takeaway-check');
        expect(api.takeawayPayPosts, hasLength(1));
        expect(find.textContaining('Không thu lại'), findsOneWidget);
        expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
        expect(disk.text, isNot(contains(key)));
        expect(api.takeawayPayments['ta-1'], hasLength(1));
      },
    );

    testWidgets(
      'a request that never reached the Backend is resent verbatim: same key and body, money recorded once',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..dropNextTakeawayPayBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester, tendered: '100000');
        expect(api.allOrders['ta-1']!['paymentStatus'], 'Unpaid');

        await tapKey(tester, 'takeaway-check');
        expect(find.textContaining('chưa thấy khoản thu'), findsOneWidget);
        expect(api.takeawayPayPosts, hasLength(1));

        await tapKey(tester, 'takeaway-resend');
        expect(api.takeawayPayPosts, hasLength(2));
        expect(api.takeawayPayPosts[1].key, api.takeawayPayPosts[0].key);
        expect(api.takeawayPayPosts[1].body, api.takeawayPayPosts[0].body);
        expect(api.takeawayPayments['ta-1'], hasLength(1));
        expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
      },
    );

    testWidgets(
      'across a restart the payment is listed, not sent; "check" finds it paid, and no second payment is made',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..loseNextTakeawayPayAnswer = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester);

        await restart(tester, api, disk);
        expect(api.takeawayPayPosts, hasLength(1));
        expect(find.byKey(const Key('recovery-banner')), findsOneWidget);
        expect(find.textContaining('Thu tiền mặt đơn TA-001'), findsWidgets);
        expect(find.text('Mở đơn mang về'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('recovery-check-0')));
        await tester.tap(find.byKey(const Key('recovery-check-0')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.takeawayPayPosts, hasLength(1));
        expect(find.byKey(const Key('recovery-check-0')), findsNothing);
        expect((await _onDisk(disk)), isEmpty);
      },
    );

    testWidgets(
      'if the order was cancelled meanwhile the old request cannot be resent, only dropped after a confirmation',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..dropNextTakeawayPayBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester);
        api.allOrders['ta-1']!['status'] = 'Cancelled';

        await tapKey(tester, 'takeaway-check');
        expect(
          find.textContaining('yêu cầu thanh toán cũ không còn dùng được'),
          findsWidgets,
        );
        expect(find.byKey(const Key('takeaway-resend')), findsNothing);

        await tapKey(tester, 'takeaway-discard');
        expect(find.text('Bỏ yêu cầu chưa xác minh?'), findsOneWidget);
        await tester.tap(find.text('Quay lại'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('takeaway-uncertain')), findsOneWidget);

        await tapKey(tester, 'takeaway-discard');
        await tester.tap(find.byKey(const Key('takeaway-confirm-action')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
        expect(api.takeawayPayPosts, hasLength(1));
        expect((await _onDisk(disk)), isEmpty);
      },
    );

    testWidgets(
      'an answer that does not match the request is not trusted: the request stays pending, nothing is shown as recorded',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..mismatchNextTakeawayReceipt = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await payCash(tester);
        expect(find.byKey(const Key('takeaway-uncertain')), findsOneWidget);
        expect(find.textContaining('Backend đã ghi nhận thu'), findsNothing);
        expect(disk.text, contains(api.takeawayPayPosts.single.key!));
      },
    );

    testWidgets('a payment that cannot be written down is not sent', (
      tester,
    ) async {
      final api = CashierApi()..addTakeaway();
      final disk = MemoryJournalStore()..failWrites = true;
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        journal: RecoveryJournal(disk),
      );
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      await payCash(tester);
      expect(api.takeawayPayPosts, isEmpty);
      expect(api.allOrders['ta-1']!['paymentStatus'], 'Unpaid');
      expect(find.byKey(const Key('takeaway-uncertain')), findsNothing);
    });

    testWidgets('declining the cash dialog sends nothing', (tester) async {
      final api = CashierApi()..addTakeaway();
      await pumpCashier(tester, api: api, payments: true);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      await tapKey(tester, 'takeaway-cash');
      // "Received" not ticked: confirm is off.
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('cash-confirm')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.takeawayPayPosts, isEmpty);
    });

    testWidgets(
      'a table order is listed with its drinks and the way to its bill, never with a money button',
      (tester) async {
        final api = CashierApi()..addTakeaway();
        api.allOrders['dine-1'] = {
          'id': 'dine-1',
          'orderCode': 'DI-001',
          'branchId': 'branch-id',
          'status': 'Ready',
          'paymentStatus': 'Unpaid',
          'type': 'DineIn',
          'finalAmount': 45000,
          'tableNumber': 'S01',
          'tableId': 't1',
          'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
          'items': <Object>[],
        };
        await pumpCashier(tester, api: api, payments: true);
        await openTakeaway(tester);
        expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
        await tester.tap(find.byKey(const Key('takeaway-row-DI-001')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('work-detail-bill-note')), findsOneWidget);
        expect(find.byKey(const Key('work-open-bill')), findsOneWidget);
        expect(find.byKey(const Key('takeaway-cash')), findsNothing);
        expect(find.byKey(const Key('takeaway-transfer')), findsNothing);
      },
    );
  });

  group('handing the drinks over', () {
    testWidgets('only a Ready order that is not delivered has the button', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway(id: 'ta-1', code: 'TA-001', status: 'Preparing');
      await pumpCashier(tester, api: api);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      expect(find.byKey(const Key('takeaway-deliver')), findsNothing);
      api.allOrders['ta-1']!['status'] = 'Ready';
      await tapKey(tester, 'takeaway-reload');
      expect(find.byKey(const Key('takeaway-deliver')), findsOneWidget);
    });

    testWidgets('a lost answer is checked by reading the order again', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..loseNextDeliverAnswer = true;
      await pumpCashier(tester, api: api);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      await deliver(tester);
      expect(api.deliverPosts, hasLength(1));
      expect(find.textContaining('phản hồi bị mất'), findsOneWidget);
      expect(find.byKey(const Key('takeaway-deliver')), findsNothing);
    });

    testWidgets(
      'a request that never arrived says the hand-over is not recorded, and the button stays',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway()
          ..dropNextDeliverBeforeApply = true;
        await pumpCashier(tester, api: api);
        await openTakeaway(tester);
        await selectOrder(tester, 'TA-001');
        await deliver(tester);
        expect(find.textContaining('Chưa nhận được phản hồi'), findsOneWidget);
        expect(find.byKey(const Key('takeaway-deliver')), findsOneWidget);
      },
    );

    testWidgets('a refusal (409) is explained and the order is read again', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway()
        ..refuseNextDeliverWith = 409;
      await pumpCashier(tester, api: api);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      await deliver(tester);
      expect(
        find.textContaining('Đơn đã thay đổi hoặc đã được giao'),
        findsOneWidget,
      );
    });

    testWidgets('declining the confirmation sends nothing', (tester) async {
      final api = CashierApi()..addTakeaway();
      await pumpCashier(tester, api: api);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      await tapKey(tester, 'takeaway-deliver');
      expect(find.text('Giao món cho khách?'), findsOneWidget);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(api.deliverPosts, isEmpty);
    });
  });

  group('sizes and state', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'list, detail and a pending payment fit at ${entry.key} with text x$scale',
          (tester) async {
            final api = CashierApi()
              ..addTakeaway()
              ..addTakeaway(id: 'ta-2', code: 'TA-002', name: 'Lan')
              ..loseNextTakeawayPayAnswer = true;
            await pumpCashier(
              tester,
              api: api,
              payments: true,
              size: entry.value,
              textScale: scale,
            );
            await openTakeaway(tester);
            expect(tester.takeException(), isNull);
            await selectOrder(tester, 'TA-001');
            expect(tester.takeException(), isNull);
            await payCash(tester);
            expect(tester.takeException(), isNull);
            expect(api.takeawayPayPosts, hasLength(1));
            // In a short window at large text the block is reached by scrolling the detail; it is always there.
            final pending = find.byKey(const Key('takeaway-uncertain'));
            await reveal(tester, pending);
            expect(pending, findsOneWidget);
          },
        );
      }
    }

    testWidgets('resizing keeps the selected order and what the screen says', (
      tester,
    ) async {
      final api = CashierApi()..addTakeaway();
      await pumpCashier(tester, api: api, payments: true);
      await openTakeaway(tester);
      await selectOrder(tester, 'TA-001');
      expect(find.text('Đơn TA-001'), findsOneWidget);

      setWindow(tester, const Size(700, 600));
      await tester.pumpAndSettle();
      // A narrow window shows the detail alone, with a way back to the list.
      expect(find.text('Đơn TA-001'), findsOneWidget);
      expect(find.byKey(const Key('takeaway-detail-back')), findsOneWidget);
      await tester.tap(find.byKey(const Key('takeaway-detail-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
      expect(find.text('Đơn TA-001'), findsNothing);

      setWindow(tester, const Size(1366, 768));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
    });

    testWidgets(
      'only a counter role sees the Cashier workspace (the Barista does not get takeaway money)',
      (tester) async {
        final api = CashierApi()
          ..role = 'Barista'
          ..addTakeaway();
        await pumpCashier(tester, api: api, payments: true);
        expect(find.byKey(const Key('cashier-tab-takeaway')), findsNothing);
        expect(api.takeawayPayPosts, isEmpty);
      },
    );
  });
}

Future<List<PendingCommand>> _onDisk(MemoryJournalStore disk) async {
  final journal = RecoveryJournal(disk);
  await journal.load();
  return journal.entries;
}
