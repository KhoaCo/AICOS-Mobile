import 'package:aicos_mobile/desktop/receipts/desktop_receipt_printer.dart';
import 'package:aicos_mobile/desktop/work_orders.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_receipt_test.dart' show RecordingPrinter;
import 'desktop_test_helpers.dart' show windowSizes;

MainOrder order({
  String status = 'Pending',
  String pay = 'Unpaid',
  String type = 'DineIn',
  bool delivered = false,
}) => MainOrder.fromJson({
  'id': 'o',
  'orderCode': 'X-1',
  'status': status,
  'paymentStatus': pay,
  'type': type,
  'finalAmount': 1000,
  'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
  if (delivered) 'deliveredAtUtc': DateTime.now().toUtc().toIso8601String(),
  'items': <Object>[],
});

Future<void> openOrders(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-takeaway')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-takeaway')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> pick(WidgetTester tester, String code) async {
  final row = find.byKey(Key('takeaway-row-$code'));
  await tester.ensureVisible(row);
  await tester.pump();
  await tester.tap(row);
  await settle(tester);
  await tester.pumpAndSettle();
}

String chipText(WidgetTester tester, String key) => tester
    .widget<Text>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)),
    )
    .data!;

void main() {
  group('where an order stands', () {
    test('one state per order, in the words of the page', () {
      expect(WorkStatus.of(order()), WorkStatus.waiting);
      expect(WorkStatus.of(order(status: 'Confirmed')), WorkStatus.waiting);
      expect(WorkStatus.of(order(status: 'Preparing')), WorkStatus.brewing);
      expect(WorkStatus.of(order(status: 'Ready')), WorkStatus.serving);
      // Served and still unpaid waits for the bill; paid is done.
      expect(
        WorkStatus.of(order(status: 'Ready', delivered: true)),
        WorkStatus.unpaid,
      );
      expect(
        WorkStatus.of(order(status: 'Completed', pay: 'Paid')),
        WorkStatus.done,
      );
      expect(WorkStatus.of(order(status: 'Cancelled')), WorkStatus.cancelled);
      // A takeaway order not paid yet waits for its money first; paid, it follows the drinks.
      expect(
        WorkStatus.of(order(type: 'Takeaway', status: 'Preparing')),
        WorkStatus.unpaid,
      );
      expect(
        WorkStatus.of(
          order(type: 'Takeaway', status: 'Preparing', pay: 'Paid'),
        ),
        WorkStatus.brewing,
      );
    });

    test('the chips pick their orders', () {
      final takeaway = order(type: 'Takeaway', status: 'Ready', pay: 'Paid');
      expect(WorkFilter.takeaway.matches(takeaway), isTrue);
      expect(WorkFilter.takeaway.matches(order()), isFalse);
      expect(WorkFilter.serving.matches(takeaway), isTrue);
      expect(WorkFilter.unpaid.matches(takeaway), isFalse);
      expect(WorkFilter.all.matches(order(status: 'Cancelled')), isTrue);
    });
  });

  group('the Đơn hàng page', () {
    testWidgets('the title, the table of both kinds of order and the states', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn()
        ..addTakeaway(id: 'ta-1', code: 'TA-001');
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      expect(
        find.text('Theo dõi và xử lý đơn tại chỗ, mang đi theo phiên làm việc'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('work-titles')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-row-DI-001')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
      // The table order is Ready and not served: to serve. The takeaway one is unpaid.
      expect(
        find.descendant(
          of: find.byKey(const Key('takeaway-row-DI-001')),
          matching: find.text('Chờ phục vụ'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('takeaway-row-DI-001')),
          matching: find.text('Bàn S01 • Tại chỗ'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('takeaway-row-DI-001')),
          matching: find.text('2 món'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('takeaway-row-TA-001')),
          matching: find.text('Chờ thanh toán'),
        ),
        findsOneWidget,
      );
      expect(find.text('Tất cả (2)'), findsOneWidget);
      expect(find.text('Chờ phục vụ (1)'), findsOneWidget);
      expect(find.text('Chờ thanh toán (1)'), findsOneWidget);
      expect(find.text('Mang đi (1)'), findsOneWidget);
      expect(api.writes, isEmpty);
    });

    testWidgets('the search finds a code, a table or a drink, and clears', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn()
        ..addTakeaway(id: 'ta-1', code: 'TA-001');
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      await tester.enterText(find.byKey(const Key('work-search')), 'phin');
      await tester.pumpAndSettle();
      // Both orders carry a Phin Sữa Đá in the fake.
      expect(find.byKey(const Key('takeaway-row-DI-001')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('work-search')), 'S01');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-DI-001')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-row-TA-001')), findsNothing);
      await tester.enterText(find.byKey(const Key('work-search')), 'khong co');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-empty')), findsOneWidget);
      await tester.tap(find.byKey(const Key('work-search-clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
    });

    testWidgets(
      'seven orders to a page, and a chip goes back to the first page',
      (tester) async {
        final api = CashierApi();
        for (var i = 1; i <= 9; i++) {
          api.addTakeaway(id: 'ta-$i', code: 'TA-00$i', status: 'Preparing');
        }
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        expect(find.text('Hiển thị 1–7 / 9 đơn hàng'), findsOneWidget);
        await tester.tap(find.byKey(const Key('work-next')));
        await tester.pumpAndSettle();
        expect(find.text('Hiển thị 8–9 / 9 đơn hàng'), findsOneWidget);
        await tester.tap(find.byKey(const Key('work-filter-unpaid')));
        await tester.pumpAndSettle();
        expect(find.text('Hiển thị 1–7 / 9 đơn hàng'), findsOneWidget);
        await tester.tap(find.byKey(const Key('work-filter-brewing')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('takeaway-empty')), findsOneWidget);
        expect(find.text('Hiển thị 0 đơn hàng'), findsOneWidget);
      },
    );

    testWidgets('"Hôm nay" hides an older order that "Tất cả ngày" shows', (
      tester,
    ) async {
      final api = CashierApi()
        ..addTakeaway(id: 'ta-1', code: 'TA-001')
        ..addTakeaway(id: 'ta-2', code: 'TA-002');
      api.allOrders['ta-2']!['createdAtUtc'] = DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 3))
          .toIso8601String();
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      expect(find.byKey(const Key('takeaway-row-TA-001')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-row-TA-002')), findsNothing);
      await tester.tap(find.byKey(const Key('work-day')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('work-day-all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-TA-002')), findsOneWidget);
    });

    testWidgets(
      'a table order opens with its drinks, total and the way to its bill',
      (tester) async {
        final api = CashierApi()..addDineIn();
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        expect(find.byKey(const Key('work-detail-title')), findsNothing);
        await pick(tester, 'DI-001');
        expect(find.text('Chi tiết đơn DI-001'), findsOneWidget);
        expect(chipText(tester, 'work-detail-status'), 'Chờ phục vụ');
        expect(find.text('Bàn S01 • Tại chỗ'), findsWidgets);
        // No cashier on it: the guest sent it from the QR on the table.
        expect(
          tester.widget<Text>(find.byKey(const Key('work-detail-source'))).data,
          'Nguồn: Quét QR tại bàn',
        );
        expect(find.text('2x'), findsOneWidget);
        expect(find.text('Phin Sữa Đá'), findsWidgets);
        expect(
          tester.widget<Text>(find.byKey(const Key('work-detail-total'))).data,
          '90.000đ',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('work-detail-bill-note')))
              .data,
          'Đơn tại chỗ thanh toán theo Bill phiên bàn S01.',
        );
        // No money is taken for a table order here.
        expect(find.byKey(const Key('takeaway-pay-menu')), findsNothing);
        await tester.tap(find.byKey(const Key('work-open-bill')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('work-detail-title')), findsNothing);
        expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets(
      '"Gọi thêm món" opens the sales page for that table; a cancelled order has neither',
      (tester) async {
        final api = CashierApi()
          ..addDineIn()
          ..addDineIn(id: 'di-2', code: 'DI-002', status: 'Cancelled');
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        await pick(tester, 'DI-002');
        expect(find.byKey(const Key('work-add-items')), findsNothing);
        await pick(tester, 'DI-001');
        await tester.tap(find.byKey(const Key('work-add-items')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('work-detail-title')), findsNothing);
        expect(find.byKey(const Key('order-send')), findsOneWidget);
      },
    );

    testWidgets('a pre-order says when the guest comes for it', (tester) async {
      final at = DateTime.now().add(const Duration(hours: 2));
      final api = CashierApi()
        ..addTakeaway(id: 'ta-1', code: 'TA-001', pickupAt: at)
        ..addTakeaway(id: 'ta-2', code: 'TA-002');
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      expect(find.byKey(const Key('work-pickup-TA-001')), findsOneWidget);
      expect(find.byKey(const Key('work-pickup-TA-002')), findsNothing);
      await pick(tester, 'TA-001');
      expect(find.byKey(const Key('takeaway-pickup-slot')), findsOneWidget);
      await pick(tester, 'TA-002');
      expect(find.byKey(const Key('takeaway-pickup-slot')), findsNothing);
    });

    testWidgets('an order a cashier took says so', (tester) async {
      final api = CashierApi()..addDineIn();
      api.allOrders['di-1']!['cashierId'] = 'user-id';
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      await pick(tester, 'DI-001');
      expect(
        tester.widget<Text>(find.byKey(const Key('work-detail-source'))).data,
        startsWith('Nguồn: Thu ngân'),
      );
    });

    testWidgets(
      'a table order the Bar has not taken yet says the cashier has nothing to accept',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(status: 'Pending')
          ..addDineIn(id: 'di-2', code: 'DI-002');
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        await pick(tester, 'DI-001');
        expect(chipText(tester, 'work-detail-status'), 'Chờ nhận');
        expect(find.byKey(const Key('work-detail-hint')), findsOneWidget);
        // Once it is further on there is nothing to say.
        await pick(tester, 'DI-002');
        expect(find.byKey(const Key('work-detail-hint')), findsNothing);
      },
    );

    testWidgets(
      'a takeaway order can be printed from this page, an estimate while unpaid and the bill once paid',
      (tester) async {
        final api = CashierApi()
          ..addTakeaway(id: 'ta-1', code: 'TA-001')
          ..addTakeaway(
            id: 'ta-2',
            code: 'TA-002',
            status: 'Completed',
            paymentStatus: 'Paid',
          );
        for (final id in ['ta-1', 'ta-2']) {
          api.allOrders[id]!['items'] = [
            {
              'productName': 'Phin Sữa Đá',
              'quantity': 2,
              'unitPrice': 45000,
              'totalPrice': 90000,
            },
          ];
        }
        api.takeawayPayments['ta-2'] = [
          {
            ...api.takeawayPayment(api.allOrders['ta-2']!, 'Cash', 100000),
            'paidAtUtc': DateTime.now().toUtc().toIso8601String(),
            'change': 10000,
          },
        ];
        await pumpCashier(tester, api: api, payments: true);
        await openOrders(tester);
        Future<void> print(String code, String preview) async {
          await pick(tester, code);
          expect(
            find.descendant(
              of: find.byKey(const Key('takeaway-print')),
              matching: find.text('In bill'),
            ),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('takeaway-print')));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(find.text(preview), findsOneWidget);
          await tester.tap(find.byKey(const Key('receipt-close')));
          await tester.pumpAndSettle();
        }

        await print('TA-001', 'Xem trước bill');
        await print('TA-002', 'Xem trước bill');
      },
    );

    testWidgets(
      'a takeaway bill names the cashier: the one printing it while unpaid, the one who took the money once paid',
      (tester) async {
        final printer = RecordingPrinter(PrintOutcome.handedOff);
        final api = CashierApi()
          ..addTakeaway(id: 'ta-1', code: 'TA-001')
          ..addTakeaway(
            id: 'ta-2',
            code: 'TA-002',
            status: 'Completed',
            paymentStatus: 'Paid',
          );
        for (final id in ['ta-1', 'ta-2']) {
          api.allOrders[id]!['items'] = [
            {
              'productName': 'Phin Sữa Đá',
              'quantity': 2,
              'unitPrice': 45000,
              'totalPrice': 90000,
            },
          ];
        }
        // The Payments list carries only the cashier's id, as the Backend does.
        api.takeawayPayments['ta-2'] = [
          {
            ...api.takeawayPayment(api.allOrders['ta-2']!, 'Cash', 100000),
            'paidAtUtc': DateTime.now().toUtc().toIso8601String(),
            'change': 10000,
          },
        ];
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          receiptPrinter: printer,
        );
        await openOrders(tester);
        Future<String> bill(String code) async {
          await pick(tester, code);
          await tester.tap(find.byKey(const Key('takeaway-print')));
          await settle(tester);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('receipt-print')));
          await settle(tester);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('receipt-close')));
          await tester.pumpAndSettle();
          return printer.jobs.last;
        }

        final unpaid = await bill('TA-001');
        expect(unpaid, contains('Thu ngân'));
        expect(unpaid, contains('Thu ngân thử nghiệm'));
        final paid = await bill('TA-002');
        expect(paid, contains('Thu ngân thử nghiệm'));
        expect(paid, isNot(contains('Chưa xác minh tên')));
      },
    );

    testWidgets('a takeaway order opens with its payment and hand-over', (
      tester,
    ) async {
      final api = CashierApi()..addTakeaway(id: 'ta-1', code: 'TA-001');
      await pumpCashier(tester, api: api, payments: true);
      await openOrders(tester);
      await pick(tester, 'TA-001');
      expect(find.text('Đơn TA-001'), findsOneWidget);
      expect(find.byKey(const Key('takeaway-pay-menu')), findsOneWidget);
      expect(find.byKey(const Key('work-detail-title')), findsNothing);
    });

    testWidgets('a narrow window shows the order alone, with the way back', (
      tester,
    ) async {
      final api = CashierApi()..addDineIn();
      await pumpCashier(tester, api: api, size: const Size(800, 600));
      await openOrders(tester);
      await pick(tester, 'DI-001');
      expect(find.byKey(const Key('work-detail-title')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-row-DI-001')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('work-detail-back')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('work-detail-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-DI-001')), findsOneWidget);
    });

    testWidgets('a failed read says so and can be tried again', (tester) async {
      final api = CashierApi()..ordersListFails = true;
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      expect(find.text('Chưa tải được đơn hàng'), findsOneWidget);
      api.ordersListFails = false;
      api.addDineIn();
      await tester.tap(find.text('Thử lại'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('takeaway-row-DI-001')), findsOneWidget);
    });

    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('the page fits at ${entry.key} with text x$scale', (
          tester,
        ) async {
          final api = CashierApi();
          for (var i = 1; i <= 9; i++) {
            api.addTakeaway(id: 'ta-$i', code: 'TA-00$i', status: 'Preparing');
          }
          api.addDineIn();
          await pumpCashier(
            tester,
            api: api,
            size: entry.value,
            textScale: scale,
          );
          await openOrders(tester);
          expect(tester.takeException(), isNull);
          await pick(tester, 'DI-001');
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('work-detail-title')), findsOneWidget);
        });
      }
    }
  });
}
