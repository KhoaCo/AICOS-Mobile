import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/product_sales.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';

typedef Line = (String id, String name, int quantity, int total);

/// An order as the Backend lists it, with its lines.
Map<String, dynamic> order(
  String id,
  List<Line> lines, {
  String status = 'Completed',
  String payment = 'Paid',
}) => {
  'id': id,
  'orderCode': 'OD-$id',
  'branchId': 'branch-id',
  'status': status,
  'paymentStatus': payment,
  'type': 'Takeaway',
  'finalAmount': lines.fold<int>(0, (s, l) => s + l.$4),
  'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
  'items': [
    for (final l in lines)
      {
        'productId': l.$1,
        'productName': l.$2,
        'quantity': l.$3,
        'totalPrice': l.$4,
      },
  ],
};

void main() {
  group('what the products sold', () {
    ProductSales of(
      List<Map<String, dynamic>> orders, {
      bool partial = false,
    }) => ProductSales.fromOrders(
      orders.map(MainOrder.fromJson),
      partial: partial,
    );

    test('only paid or completed orders that were not voided count', () {
      final sales = of([
        order('a', [('p1', 'Phin Sữa Đá', 2, 90000)]),
        order(
          'b',
          [('p1', 'Phin Sữa Đá', 1, 45000)],
          status: 'Ready',
          payment: 'Paid',
        ),
        // Not paid, not done yet.
        order(
          'c',
          [('p1', 'Phin Sữa Đá', 5, 225000)],
          status: 'Ready',
          payment: 'Unpaid',
        ),
        // Cancelled, even if it had been paid.
        order(
          'd',
          [('p1', 'Phin Sữa Đá', 7, 315000)],
          status: 'Cancelled',
          payment: 'Paid',
        ),
        order(
          'e',
          [('p1', 'Phin Sữa Đá', 3, 135000)],
          status: 'NoShow',
          payment: 'Paid',
        ),
      ]);
      expect(sales.soldOrders, 2);
      expect(sales.products.single.cups, 3);
      expect(sales.products.single.revenue, 135000);
    });

    test(
      'the best seller is first, the same cups by name, lines of one product add up',
      () {
        final sales = of([
          order('a', [
            ('p1', 'Bạc Xỉu', 2, 80000),
            ('p2', 'Cà Phê Đen', 1, 30000),
          ]),
          order('b', [
            ('p2', 'Cà Phê Đen', 1, 30000),
            ('p3', 'Americano', 2, 80000),
          ]),
          // Two lines of the same product in one order: two cups, one order.
          order('c', [
            ('p3', 'Americano', 1, 40000),
            ('p3', 'Americano', 1, 40000),
          ]),
        ]);
        expect(sales.products.map((p) => p.name), [
          'Americano',
          'Bạc Xỉu',
          'Cà Phê Đen',
        ]);
        expect(sales.products.map((p) => p.cups), [4, 2, 2]);
        expect(sales.products.first.orders, 2);
        expect(sales.products.first.revenue, 160000);
        expect(sales.totalCups, 8);
        expect(sales.totalRevenue, 300000);
      },
    );

    test(
      'lines without a name are left out, and nothing sold gives an empty list',
      () {
        expect(
          of([
            order('a', [('p1', '  ', 2, 1000)]),
          ]).products,
          isEmpty,
        );
        expect(of(const []).soldOrders, 0);
      },
    );
  });

  group('the products on the report screen', () {
    Future<void> openReports(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const Key('cashier-tab-reports')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-tab-reports')));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    String text(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    CashierApi withOrders() {
      final api = CashierApi();
      api.allOrders
        ..['a'] = order('a', [
          ('p1', 'Phin Sữa Đá', 3, 135000),
          ('p2', 'Bạc Xỉu', 1, 40000),
        ])
        ..['b'] = order('b', [('p1', 'Phin Sữa Đá', 2, 90000)])
        ..['c'] = order(
          'c',
          [('p2', 'Bạc Xỉu', 1, 40000)],
          status: 'Ready',
          payment: 'Unpaid',
        );
      return api;
    }

    List<Map<String, String>> rangeQueries(CashierApi api) => [
      for (final q in api.orderListQueries)
        if (q.containsKey('from')) q,
    ];

    testWidgets('the report lists the best sellers with cups and money', (
      tester,
    ) async {
      final api = withOrders();
      await pumpCashier(tester, api: api, size: const Size(1600, 1100));
      await openReports(tester);
      expect(find.text('Món bán chạy'), findsOneWidget);
      expect(find.text('Phin Sữa Đá'), findsOneWidget);
      expect(text(tester, 'product-cups-0'), '5 ly');
      expect(text(tester, 'product-cups-1'), '1 ly');
      // The unpaid order is not counted.
      expect(text(tester, 'products-total'), 'Tổng 6 ly · 2 món · 2 đơn');
      expect(find.byKey(const Key('products-partial')), findsNothing);
      expect(api.writes, isEmpty);
    });

    testWidgets(
      'it reads the orders of the chosen range, and only on the report',
      (tester) async {
        final api = withOrders();
        await pumpCashier(tester, api: api, size: const Size(1600, 1100));
        // The transaction history does not read the orders of a range.
        await tester.ensureVisible(
          find.byKey(const Key('cashier-tab-transactions')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('cashier-tab-transactions')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(rangeQueries(api), isEmpty);
        await openReports(tester);
        final first = rangeQueries(api).single;
        expect(first['branchId'], 'branch-id');
        expect(first['from'], first['to']);
        expect(first['from'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
        expect(first['limit'], '200');
        expect(first.containsKey('includePaid'), isFalse);
        api.orderListQueries.clear();
        await tester.tap(find.byKey(const Key('report-preset-last7')));
        await settle(tester);
        await tester.pumpAndSettle();
        final week = rangeQueries(api).single;
        expect(
          DateTime.parse(
            week['to']!,
          ).difference(DateTime.parse(week['from']!)).inDays,
          6,
        );
      },
    );

    testWidgets('a range with nothing sold says so', (tester) async {
      await pumpCashier(
        tester,
        api: CashierApi(),
        size: const Size(1600, 1100),
      );
      await openReports(tester);
      expect(find.byKey(const Key('products-empty')), findsOneWidget);
    });

    testWidgets('failing leaves the report as it is and can be retried', (
      tester,
    ) async {
      final api = withOrders();
      await pumpCashier(tester, api: api, size: const Size(1600, 1100));
      api.ordersListFails = true;
      await openReports(tester);
      expect(find.byKey(const Key('products-error')), findsOneWidget);
      expect(find.byKey(const Key('report-error')), findsNothing);
      expect(find.byKey(const Key('report-total')), findsOneWidget);
      api.ordersListFails = false;
      await tester.tap(find.byKey(const Key('products-retry')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('products-error')), findsNothing);
      expect(text(tester, 'product-cups-0'), '5 ly');
    });

    testWidgets('more orders than are read says only the newest were counted', (
      tester,
    ) async {
      final api = CashierApi();
      for (var i = 0; i < 1001; i++) {
        api.allOrders['o$i'] = order('o$i', [('p1', 'Phin Sữa Đá', 1, 45000)]);
      }
      await pumpCashier(tester, api: api, size: const Size(1600, 1100));
      await openReports(tester);
      final offsets = rangeQueries(api).map((q) => q['offset']).toList();
      expect(offsets, ['0', '200', '400', '600', '800']);
      expect(find.byKey(const Key('products-partial')), findsOneWidget);
      expect(text(tester, 'product-cups-0'), '1000 ly');
    });

    testWidgets('fewer orders than a page are read in one go', (tester) async {
      final api = withOrders();
      await pumpCashier(tester, api: api, size: const Size(1600, 1100));
      await openReports(tester);
      expect(rangeQueries(api), hasLength(1));
    });
  });
}
