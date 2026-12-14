import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;

CashierApi withOrders() => CashierApi()
  ..addDineIn(id: 'di-1', code: 'DI-001', status: 'Confirmed')
  ..addDineIn(id: 'di-2', code: 'DI-002')
  ..addTakeaway(id: 'ta-1', code: 'TA-001', name: 'Minh')
  ..addTakeaway(
    id: 'ta-2',
    code: 'TA-002',
    name: 'Lan',
    status: 'Preparing',
    paymentStatus: 'Paid',
  )
  ..addTakeaway(
    id: 'ta-3',
    code: 'TA-003',
    name: 'Hùng',
    status: 'Completed',
    paymentStatus: 'Paid',
    delivered: true,
  )
  // Completed but never marked handed over: only its status says it is finished.
  ..addTakeaway(
    id: 'ta-4',
    code: 'TA-004',
    name: 'Bình',
    status: 'Completed',
    paymentStatus: 'Paid',
  )
  // Handed over but not paid: still to deal with, but no longer waiting to be served.
  ..addTakeaway(id: 'ta-5', code: 'TA-005', name: 'Cúc', delivered: true);

Future<void> tapVisible(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('four figures and the chart', () {
    testWidgets(
      'cash, QR, total confirmed and the number of collections come from the hệ thống and are named as collections, not sales',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        expect(
          find.descendant(
            of: find.byKey(const Key('kpi-cash')),
            matching: find.text('25.000đ'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('kpi-qr')),
            matching: find.text('50.000đ'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('kpi-total')),
            matching: find.text('75.000đ'),
          ),
          findsOneWidget,
        );
        expect(find.text('Tổng thu đã xác nhận'), findsOneWidget);
        expect(find.text('Không phải doanh thu thuần'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('kpi-count')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
        expect(find.text('Tổng doanh thu'), findsNothing);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets(
      'a failed collections read shows the error, not invented figures',
      (tester) async {
        await pumpCashier(tester, api: CashierApi()..collectionsFail = true);
        expect(find.byKey(const Key('home-kpi-error')), findsOneWidget);
        expect(find.byKey(const Key('kpi-total')), findsNothing);
      },
    );

    testWidgets('the chart has one bar per hour that has collections', (
      tester,
    ) async {
      await pumpCashier(tester);
      await tester.pumpAndSettle();
      final hour = DateTime.now().hour;
      expect(find.byKey(Key('bar-$hour')), findsOneWidget);
      expect(find.byKey(const Key('chart-empty')), findsNothing);
    });

    testWidgets('no collections today: the chart says so', (tester) async {
      await pumpCashier(tester, api: CashierApi()..collectionsEmpty = true);
      expect(find.byKey(const Key('chart-empty')), findsOneWidget);
    });
  });

  group('orders to deal with', () {
    testWidgets(
      'the list has column titles, and a handed-over unpaid order is lilac, a brewing one amber',
      (tester) async {
        await pumpCashier(
          tester,
          api: withOrders(),
          size: const Size(1920, 1080),
        );
        await tester.pumpAndSettle();
        final header = find.byKey(const Key('home-orders-header'));
        expect(header, findsOneWidget);
        for (final title in [
          'Đơn hàng',
          'Bàn / Phiên',
          'Trạng thái',
          'Thời gian',
          'Tổng tiền',
        ]) {
          expect(
            find.descendant(of: header, matching: find.text(title)),
            findsOneWidget,
          );
        }
        Color chipColor(String code) {
          final chip = find.descendant(
            of: find.byKey(Key('home-order-$code')),
            matching: find.byType(Container),
          );
          for (final element in chip.evaluate()) {
            final deco = (element.widget as Container).decoration;
            if (deco is BoxDecoration && deco.color != null) {
              return deco.color!;
            }
          }
          throw StateError('no chip in $code');
        }

        // TA-005: handed over and unpaid; DI-001: confirmed, being made.
        expect(chipColor('TA-005'), const Color(0xFFE9E3FA));
        expect(chipColor('DI-001'), const Color(0xFFFCE8C8));
      },
    );

    testWidgets(
      'every row has the same height and its columns line up under the titles',
      (tester) async {
        for (final size in const [Size(1920, 1080), Size(1366, 768)]) {
          await pumpCashier(tester, api: withOrders(), size: size);
          await tester.pumpAndSettle();
          final heights = {
            for (final code in ['DI-001', 'DI-002', 'TA-001', 'TA-005'])
              tester.getSize(find.byKey(Key('home-order-$code'))).height,
          };
          expect(heights, hasLength(1), reason: '$size');
          Finder inRow(String code, Finder what) => find.descendant(
            of: find.byKey(Key('home-order-$code')),
            matching: what,
          );
          Finder inHeader(String title) => find.descendant(
            of: find.byKey(const Key('home-orders-header')),
            matching: find.text(title),
          );
          // Left edges of the first four columns, right edge of the total.
          expect(
            tester.getTopLeft(inRow('DI-001', find.text('DI-001'))).dx,
            tester.getTopLeft(inHeader('Đơn hàng')).dx,
          );
          expect(
            tester.getTopLeft(inRow('DI-001', find.text('Bàn S01'))).dx,
            tester.getTopLeft(inHeader('Bàn / Phiên')).dx,
          );
          expect(
            tester.getTopLeft(inRow('DI-001', find.text('Chờ Bar'))).dx,
            greaterThanOrEqualTo(tester.getTopLeft(inHeader('Trạng thái')).dx),
          );
          expect(
            tester
                .getTopLeft(
                  inRow('DI-001', find.textContaining(RegExp(r'^\d\d:\d\d$'))),
                )
                .dx,
            tester.getTopLeft(inHeader('Thời gian')).dx,
          );
          expect(
            tester.getTopRight(inRow('DI-001', find.text('90.000đ'))).dx,
            tester.getTopRight(inHeader('Tổng tiền')).dx,
          );
        }
      },
    );

    testWidgets(
      'the table says where each order was taken: a counter order is "Tại quầy", a takeaway order "Mang về"',
      (tester) async {
        final api = withOrders()
          ..addTakeaway(id: 'ta-6', code: 'TA-006', counter: true);
        await pumpCashier(tester, api: api, size: const Size(1920, 1080));
        await tester.pumpAndSettle();
        String where(String code) {
          final texts = find.descendant(
            of: find.byKey(Key('home-order-$code')),
            matching: find.byType(Text),
          );
          return [
            for (final e in texts.evaluate()) (e.widget as Text).data ?? '',
          ].join('|');
        }

        expect(where('TA-006'), contains('Tại quầy'));
        expect(where('TA-006'), isNot(contains('Mang về')));
        expect(where('TA-001'), contains('Mang về'));
        expect(where('DI-001'), contains('Bàn S01'));
      },
    );

    testWidgets(
      'open orders are listed with counts per filter; a finished order is not',
      (tester) async {
        await pumpCashier(tester, api: withOrders());
        await tester.pumpAndSettle();
        // 5 open: DI-001 (brewing), DI-002 and TA-001 (ready), TA-002 (brewing, paid), TA-005 (handed over, unpaid).
        expect(find.text('Tất cả (5)'), findsOneWidget);
        expect(find.text('Đang pha chế (2)'), findsOneWidget);
        expect(find.text('Chờ phục vụ (2)'), findsOneWidget);
        expect(find.text('Chờ thanh toán (4)'), findsOneWidget);
        expect(find.byKey(const Key('home-order-DI-001')), findsOneWidget);
        expect(find.byKey(const Key('home-order-TA-005')), findsOneWidget);
        // Finished: paid and handed over (TA-003), or completed (TA-004).
        expect(find.byKey(const Key('home-order-TA-003')), findsNothing);
        expect(find.byKey(const Key('home-order-TA-004')), findsNothing);
      },
    );

    testWidgets('a filter narrows the table', (tester) async {
      await pumpCashier(tester, api: withOrders());
      await tester.pumpAndSettle();
      await tapVisible(tester, 'home-filter-ready');
      expect(find.byKey(const Key('home-order-DI-002')), findsOneWidget);
      expect(find.byKey(const Key('home-order-TA-001')), findsOneWidget);
      expect(find.byKey(const Key('home-order-DI-001')), findsNothing);
      // Handed over: no longer waiting to be served.
      expect(find.byKey(const Key('home-order-TA-005')), findsNothing);
      await tapVisible(tester, 'home-filter-brewing');
      expect(find.byKey(const Key('home-order-DI-001')), findsOneWidget);
      expect(find.byKey(const Key('home-order-TA-002')), findsOneWidget);
      expect(find.byKey(const Key('home-order-DI-002')), findsNothing);
    });

    testWidgets('a row opens that order in the invoices section', (
      tester,
    ) async {
      await pumpCashier(tester, api: withOrders());
      await tester.pumpAndSettle();
      await tapVisible(tester, 'home-order-TA-001');
      expect(find.text('#TA-001'), findsOneWidget);
    });

    testWidgets('no open order says so', (tester) async {
      await pumpCashier(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-orders-empty')), findsOneWidget);
    });

    testWidgets('a failed read of the orders is shown in the table', (
      tester,
    ) async {
      await pumpCashier(tester, api: CashierApi()..takeawayListFails = true);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-orders-error')), findsOneWidget);
    });
  });

  group('quick actions', () {
    testWidgets('each action goes where it says', (tester) async {
      await pumpCashier(tester);
      await tapVisible(tester, 'quick-new-order');
      expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);

      await tester.tap(find.byKey(const Key('cashier-tab-home')));
      await settle(tester);
      await tester.pumpAndSettle();
      await tapVisible(tester, 'quick-new-takeaway');
      expect(
        find.text('Đơn mang về · tên khách không bắt buộc'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('cashier-tab-home')));
      await settle(tester);
      await tester.pumpAndSettle();
      await tapVisible(tester, 'quick-new-counter');
      expect(
        find.text('Đơn tại quầy · tên khách không bắt buộc'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('cashier-tab-home')));
      await settle(tester);
      await tester.pumpAndSettle();
      await tapVisible(tester, 'quick-invoices');
      expect(find.byKey(const Key('orders-search')), findsOneWidget);

      await tester.tap(find.byKey(const Key('cashier-tab-home')));
      await settle(tester);
      await tester.pumpAndSettle();
      await tapVisible(tester, 'quick-shifts');
      expect(find.byKey(const Key('shifts-tab-current')), findsOneWidget);
    });
  });

  group('sizes', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('home fits at ${entry.key} with text x$scale', (
          tester,
        ) async {
          await pumpCashier(
            tester,
            api: withOrders(),
            size: entry.value,
            textScale: scale,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('kpi-total')), findsOneWidget);
          expect(find.byKey(const Key('home-order-DI-001')), findsOneWidget);
        });
      }
    }
  });
}
