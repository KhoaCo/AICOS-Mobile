import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show setWindow, windowSizes;

Future<void> reveal(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 60 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -120));
    await tester.pump();
  }
  await tester.ensureVisible(target);
  await tester.pump();
}

Future<void> openOrders(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-orders')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-orders')));
  await settle(tester);
  await tester.pumpAndSettle();
}

/// The texts of one row of the table, joined.
String rowText(String code) => [
  for (final e
      in find
          .descendant(
            of: find.byKey(Key('orders-row-$code')),
            matching: find.byType(Text),
          )
          .evaluate())
    (e.widget as Text).data ?? '',
].join('|');

/// Picks a kind of order in the "Loại đơn" choice.
Future<void> pickType(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key('orders-type')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> select(WidgetTester tester, String code) async {
  final row = find.byKey(Key('orders-row-$code'));
  await reveal(tester, row);
  await tester.tap(row);
  await settle(tester);
  await tester.pumpAndSettle();
}

CashierApi seeded() => CashierApi()
  ..addDineIn(
    id: 'di-1',
    code: 'DI-001',
    status: 'Completed',
    paymentStatus: 'Paid',
  )
  ..addTakeaway(id: 'ta-1', code: 'TA-001', name: 'Minh')
  ..addTakeaway(
    id: 'ta-2',
    code: 'TA-002',
    name: 'Lan',
    status: 'Completed',
    paymentStatus: 'Paid',
    delivered: true,
  );

void main() {
  group('list', () {
    testWidgets(
      'every order is listed with where it was taken, state and amount; nothing is written',
      (tester) async {
        final api = seeded();
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        expect(
          rowText('DI-001'),
          allOf(contains('Bàn S01'), contains('Đã thanh toán')),
        );
        expect(
          rowText('TA-001'),
          allOf(contains('Mang về'), contains('Chờ thanh toán')),
        );
        expect(
          rowText('TA-002'),
          allOf(contains('Mang về'), contains('Đã thanh toán')),
        );
        expect(find.text('Hiển thị 3 hóa đơn đã tải'), findsOneWidget);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets(
      'a counter order is listed as "Tại quầy" (its note is read), in the list and in its detail',
      (tester) async {
        final api = seeded()
          ..addTakeaway(id: 'ta-3', code: 'TA-003', counter: true);
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        await tester.pumpAndSettle();
        expect(rowText('TA-003'), contains('Tại quầy'));
        expect(rowText('TA-003'), isNot(contains('Mang về')));
        expect(rowText('TA-001'), contains('Mang về'));
        await select(tester, 'TA-003');
        expect(
          tester.widget<Text>(find.byKey(const Key('orders-place'))).data,
          contains('Tại quầy'),
        );
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('the filter asks the hệ thống for that type only', (
      tester,
    ) async {
      final api = seeded();
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      await pickType(tester, 'Mang về');
      await tester.pumpAndSettle();
      expect(
        api.reads.any(
          (r) => r.contains('orders/?') && r.contains('type=Takeaway'),
        ),
        isTrue,
      );
      expect(find.byKey(const Key('orders-row-DI-001')), findsNothing);
      expect(find.byKey(const Key('orders-row-TA-001')), findsOneWidget);
      await pickType(tester, 'Tại bàn');
      expect(find.byKey(const Key('orders-row-DI-001')), findsOneWidget);
      expect(find.byKey(const Key('orders-row-TA-001')), findsNothing);
    });

    testWidgets('search narrows the loaded orders without another request', (
      tester,
    ) async {
      final api = seeded();
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      final before = api.reads.length;
      await tester.enterText(find.byKey(const Key('orders-search')), 'ta-002');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders-row-TA-002')), findsOneWidget);
      expect(find.byKey(const Key('orders-row-TA-001')), findsNothing);
      expect(api.reads.length, before);
      await tester.enterText(find.byKey(const Key('orders-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders-empty')), findsOneWidget);
    });

    testWidgets(
      'a full page offers older orders, and loading them appends without repeats',
      (tester) async {
        final api = CashierApi();
        for (var i = 1; i <= 35; i++) {
          api.addTakeaway(
            id: 'ta-$i',
            code: 'TA-${i.toString().padLeft(3, '0')}',
            name: 'K$i',
          );
        }
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        final more = find.byKey(const Key('orders-more'));
        await reveal(tester, more);
        expect(more, findsOneWidget);
        // The newest page only: the oldest five are not here yet.
        expect(find.byKey(const Key('orders-row-TA-001')), findsNothing);
        await tester.tap(more);
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.reads.any((r) => r.contains('offset=30')), isTrue);
        await reveal(tester, find.byKey(const Key('orders-row-TA-001')));
        expect(find.byKey(const Key('orders-row-TA-001')), findsOneWidget);
        expect(find.byKey(const Key('orders-more')), findsNothing);
      },
    );

    testWidgets('a failed read shows the error and can be retried', (
      tester,
    ) async {
      final api = seeded()..takeawayListFails = true;
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      expect(find.text('Chưa tải được đơn hàng'), findsOneWidget);
      api.takeawayListFails = false;
      await tester.tap(find.text('Thử lại'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders-row-DI-001')), findsOneWidget);
    });
  });

  group('the page and its filters', () {
    testWidgets(
      'the page has its own header (no greeting) with the shift, refresh and notification controls in it',
      (tester) async {
        await pumpCashier(tester, api: seeded(), size: const Size(1920, 1080));
        await openOrders(tester);
        expect(find.byKey(const Key('cashier-greeting')), findsNothing);
        expect(
          tester.widget<Text>(find.byKey(const Key('page-title'))).data,
          'Hóa đơn',
        );
        expect(
          find.text('Tra cứu, xem chi tiết và in hóa đơn tại chi nhánh'),
          findsOneWidget,
        );
        final title = tester.getRect(find.byKey(const Key('page-title')));
        for (final key in ['cashier-refresh', 'cashier-bell']) {
          final control = tester.getRect(find.byKey(Key(key)));
          expect((control.center.dy - title.center.dy).abs(), lessThan(30));
          expect(control.left, greaterThan(title.right));
        }
      },
    );

    testWidgets(
      'the payment chips count the loaded orders and narrow the table',
      (tester) async {
        await pumpCashier(tester, api: seeded());
        await openOrders(tester);
        // DI-001 and TA-002 are paid, TA-001 is waiting.
        expect(find.text('Tất cả (3)'), findsOneWidget);
        expect(find.text('Đã thanh toán (2)'), findsOneWidget);
        expect(find.text('Chờ thanh toán (1)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('orders-pay-unpaid')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('orders-row-TA-001')), findsOneWidget);
        expect(find.byKey(const Key('orders-row-TA-002')), findsNothing);
        await tester.tap(find.byKey(const Key('orders-pay-paid')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('orders-row-TA-001')), findsNothing);
        expect(find.byKey(const Key('orders-row-TA-002')), findsOneWidget);
        expect(find.byKey(const Key('orders-row-DI-001')), findsOneWidget);
      },
    );

    testWidgets('the day choice keeps today, the last 7 days or everything', (
      tester,
    ) async {
      final api = seeded();
      api.addTakeaway(id: 'ta-9', code: 'TA-009', name: 'Cũ');
      api.allOrders['ta-9']!['createdAtUtc'] = DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 3))
          .toIso8601String();
      api.addTakeaway(id: 'ta-8', code: 'TA-008', name: 'Rất cũ');
      api.allOrders['ta-8']!['createdAtUtc'] = DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 20))
          .toIso8601String();
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      Future<void> pickDay(String label) async {
        await tester.tap(find.byKey(const Key('orders-day')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      for (final code in ['TA-001', 'TA-009', 'TA-008']) {
        expect(find.byKey(Key('orders-row-$code')), findsOneWidget);
      }
      await pickDay('Hôm nay');
      expect(find.byKey(const Key('orders-row-TA-001')), findsOneWidget);
      expect(find.byKey(const Key('orders-row-TA-009')), findsNothing);
      await pickDay('7 ngày qua');
      expect(find.byKey(const Key('orders-row-TA-009')), findsOneWidget);
      expect(find.byKey(const Key('orders-row-TA-008')), findsNothing);
    });

    testWidgets(
      'the payment column says how it was paid, "Chưa thu" while unpaid, and the detail names the method',
      (tester) async {
        final api = seeded();
        api.allOrders['ta-2']!['paymentMethod'] = 'Cash';
        api.addTakeaway(
          id: 'ta-4',
          code: 'TA-004',
          name: 'Qr',
          status: 'Completed',
          paymentStatus: 'Paid',
        );
        api.allOrders['ta-4']!['paymentProvider'] = 'PayOS';
        await pumpCashier(tester, api: api, size: const Size(1920, 1080));
        await openOrders(tester);
        expect(rowText('TA-002'), contains('Tiền mặt'));
        expect(rowText('TA-004'), contains('QR'));
        expect(rowText('TA-001'), contains('Chưa thu'));
        // Paid, but the Backend does not say how: nothing is guessed.
        expect(rowText('DI-001'), contains('Đã thu'));
        await select(tester, 'TA-002');
        expect(find.text('Phương thức: Tiền mặt'), findsOneWidget);
      },
    );

    testWidgets(
      'a cancelled order says what became of its money, and its state in words',
      (tester) async {
        final api = seeded();
        api.addTakeaway(
          id: 'ta-5',
          code: 'TA-005',
          name: 'A',
          status: 'Cancelled',
          paymentStatus: 'Unpaid',
        );
        api.addTakeaway(
          id: 'ta-6',
          code: 'TA-006',
          name: 'B',
          status: 'Cancelled',
          paymentStatus: 'Paid',
        );
        api.addTakeaway(
          id: 'ta-7',
          code: 'TA-007',
          name: 'C',
          status: 'NoShow',
          paymentStatus: 'Unpaid',
        );
        api.addTakeaway(
          id: 'ta-8',
          code: 'TA-008',
          name: 'D',
          status: 'Cancelled',
          paymentStatus: 'Refunded',
        );
        await pumpCashier(tester, api: api, size: const Size(1920, 1080));
        await openOrders(tester);
        expect(
          rowText('TA-005'),
          allOf(contains('Không thu tiền'), contains('Đã hủy')),
        );
        expect(rowText('TA-006'), contains('Đã thu · chưa hoàn'));
        expect(
          rowText('TA-007'),
          allOf(contains('Không thu tiền'), contains('Khách không nhận')),
        );
        expect(rowText('TA-008'), contains('Đã hoàn tiền'));
        // The detail: the money on the top chip, the state under the time, nothing said twice.
        await select(tester, 'TA-005');
        // Two rows (TA-005, TA-007) and the chip of the detail.
        expect(find.text('Không thu tiền'), findsNWidgets(3));
        expect(find.text('Đã hủy'), findsWidgets);
      },
    );
    testWidgets(
      'the titles line up with the columns, every row is as tall as the others, at wide and medium widths',
      (tester) async {
        for (final size in const [Size(1920, 1080), Size(1366, 768)]) {
          await pumpCashier(tester, api: seeded(), size: size);
          await openOrders(tester);
          await tester.pumpAndSettle();
          final heights = {
            for (final code in ['DI-001', 'TA-001', 'TA-002'])
              tester.getSize(find.byKey(Key('orders-row-$code'))).height,
          };
          expect(heights, hasLength(1), reason: '$size');
          Finder inTitles(String title) => find.descendant(
            of: find.byKey(const Key('orders-titles')),
            matching: find.text(title),
          );
          Finder inRow(Finder what) => find.descendant(
            of: find.byKey(const Key('orders-row-DI-001')),
            matching: what,
          );
          for (final (title, cell) in [
            ('Mã HĐ', find.text('DI-001')),
            ('Bàn / Loại', find.text('Bàn S01')),
            ('Thanh toán', find.text('Đã thu')),
          ]) {
            expect(
              tester.getTopLeft(inRow(cell)).dx,
              tester.getTopLeft(inTitles(title)).dx,
              reason: '$title at $size',
            );
          }
          expect(
            tester.getTopRight(inRow(find.text('90.000đ'))).dx,
            tester.getTopRight(inTitles('Tổng tiền')).dx,
            reason: 'total at $size',
          );
        }
      },
    );

    testWidgets(
      'the original of a takeaway order opens in the takeaway list, the one of a table order at its table',
      (tester) async {
        final api = seeded();
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        await select(tester, 'TA-001');
        final open = find.byKey(const Key('orders-open-original'));
        await reveal(tester, open);
        await tester.tap(open);
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('takeaway-title')), findsOneWidget);

        await openOrders(tester);
        await select(tester, 'DI-001');
        await reveal(tester, open);
        await tester.tap(open);
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('table-detail-title')), findsOneWidget);
      },
    );
  });

  group('detail', () {
    testWidgets(
      'items, amount, settlement and the payment transactions of a paid takeaway order',
      (tester) async {
        final api = seeded();
        api.takeawayPayments['ta-2'] = [
          api.takeawayPayment(api.allOrders['ta-2']!, 'Cash', 100000),
        ];
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        await select(tester, 'TA-002');
        expect(find.text('#TA-002'), findsOneWidget);
        expect(find.textContaining('Lan'), findsWidgets);
        await reveal(tester, find.text('Phin Sữa Đá'));
        expect(find.text('2x'), findsOneWidget);
        expect(find.text('Phin Sữa Đá'), findsOneWidget);
        expect(find.byKey(const Key('orders-amount')), findsOneWidget);
        await reveal(tester, find.textContaining('Tiền mặt · Thành công'));
        expect(find.textContaining('Tiền mặt · Thành công'), findsOneWidget);
        expect(find.textContaining('Mã: REF-TA-ta-2'), findsOneWidget);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets(
      'a takeaway order prints its K80 receipt from the hệ thống data: an estimate while unpaid, the invoice when paid',
      (tester) async {
        final api = seeded();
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
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        Future<void> print(String code) async {
          await select(tester, code);
          final button = find.byKey(const Key('orders-print'));
          await reveal(tester, button);
          await tester.tap(button);
          await settle(tester);
          await tester.pumpAndSettle();
        }

        await print('TA-001');
        expect(find.text('Xem trước bill'), findsOneWidget);
        await tester.tap(find.byKey(const Key('receipt-close')));
        await tester.pumpAndSettle();
        await print('TA-002');
        expect(find.text('Xem trước bill'), findsOneWidget);
        expect(api.writes, isEmpty);
        expect(api.reads.any((r) => r.contains('/receipt')), isFalse);
      },
    );

    testWidgets(
      'a table order has no print button of its own and points to the table',
      (tester) async {
        await pumpCashier(tester, api: seeded());
        await openOrders(tester);
        await select(tester, 'DI-001');
        await reveal(tester, find.byKey(const Key('orders-print-hint')));
        expect(find.byKey(const Key('orders-print')), findsNothing);
        expect(find.byKey(const Key('orders-print-hint')), findsOneWidget);
      },
    );

    testWidgets('a table order explains where its payment is', (tester) async {
      final api = seeded();
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      await select(tester, 'DI-001');
      await reveal(tester, find.byKey(const Key('orders-no-payments')));
      expect(find.byKey(const Key('orders-no-payments')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('orders-no-payments'))).data,
        'Đơn này được trả chung trên hóa đơn của cả bàn nên không có giao dịch riêng.',
      );
    });

    testWidgets(
      'a table order paid on the table bill does not read "awaiting payment"',
      (tester) async {
        final api = seeded()..tableOrdersHaveNoOwnPayment = true;
        await pumpCashier(tester, api: api);
        await openOrders(tester);
        await select(tester, 'DI-001');
        await reveal(tester, find.byKey(const Key('orders-settlement')));
        final line = tester
            .widget<Text>(find.byKey(const Key('orders-settlement')))
            .data!;
        expect(line, contains('Đã thanh toán theo hóa đơn chung của bàn'));
        expect(line, isNot(contains('Chưa đủ thanh toán')));
      },
    );

    testWidgets('an unpaid order still says its payment is not recorded', (
      tester,
    ) async {
      final api = seeded()..tableOrdersHaveNoOwnPayment = true;
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      await select(tester, 'TA-001');
      await reveal(tester, find.byKey(const Key('orders-settlement')));
      expect(
        tester.widget<Text>(find.byKey(const Key('orders-settlement'))).data!,
        contains('Chưa đủ thanh toán'),
      );
    });

    testWidgets('a failed transaction read does not hide the order', (
      tester,
    ) async {
      final api = seeded()..paymentsListFails = true;
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      await select(tester, 'TA-001');
      expect(find.text('#TA-001'), findsOneWidget);
      await reveal(tester, find.byKey(const Key('orders-payments-error')));
      expect(find.byKey(const Key('orders-payments-error')), findsOneWidget);
    });
  });

  group('sizes and state', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('list and detail fit at ${entry.key} with text x$scale', (
          tester,
        ) async {
          final api = seeded();
          api.takeawayPayments['ta-2'] = [
            api.takeawayPayment(api.allOrders['ta-2']!, 'Cash', 100000),
          ];
          await pumpCashier(
            tester,
            api: api,
            size: entry.value,
            textScale: scale,
          );
          await openOrders(tester);
          expect(tester.takeException(), isNull);
          await select(tester, 'TA-002');
          expect(tester.takeException(), isNull);
          await reveal(tester, find.textContaining('Tiền mặt · Thành công'));
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('resizing keeps the selected order', (tester) async {
      final api = seeded();
      await pumpCashier(tester, api: api);
      await openOrders(tester);
      await select(tester, 'TA-001');
      setWindow(tester, const Size(700, 600));
      await tester.pumpAndSettle();
      expect(find.text('#TA-001'), findsOneWidget);
      await tester.tap(find.byKey(const Key('orders-detail-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders-row-TA-001')), findsOneWidget);
    });
  });
}
