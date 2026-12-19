import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_mappers.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

/// A shop that attached the signed-in customer to orders taken at the counter or to take away: they come back from the account.
class _ShopRepository extends DemoCustomerRepository {
  _ShopRepository() : super(clock: () => DateTime(2026, 11, 25, 10, 0));
  List<CustomerLiveOrder> live = [];
  int reads = 0;
  bool failing = false;

  @override
  Future<List<CustomerLiveOrder>> liveOrders(String customerId) async {
    reads++;
    if (failing) throw const CustomerApiException('offline');
    return live;
  }
}

CustomerLiveOrder _order(
  String code,
  CustomerLiveKind kind,
  GuestOrderStatus status,
) => CustomerLiveOrder(
  id: 'id-$code',
  code: code,
  kind: kind,
  status: status,
  branchName: 'Hồ Con Rùa (Q.3)',
  createdAt: DateTime(2026, 11, 25, 9, 50),
);

Future<void> _signIn(CustomerHub hub) => hub.context.login(
  CustomerDemoFixtures.customer.email,
  CustomerDemoFixtures.customerPassword,
);

void main() {
  final bar = find.byKey(const ValueKey('order-status-bar'));

  test(
    'nothing is read for a guest, and signing in reads the member orders',
    () async {
      final repo = _ShopRepository()
        ..live = [
          _order('C-1', CustomerLiveKind.counter, GuestOrderStatus.preparing),
        ];
      final hub = newTestHub(repository: repo);
      await hub.liveOrders.refresh();
      expect(repo.reads, 0);
      expect(hub.liveOrders.orders, isEmpty);

      await _signIn(hub);
      await hub.liveOrders.refresh();
      expect(hub.liveOrders.orders.map((o) => o.code), ['C-1']);

      hub.context.logout();
      expect(hub.liveOrders.orders, isEmpty);
      hub.dispose();
    },
  );

  test('a failed read keeps what was on screen', () async {
    final repo = _ShopRepository()
      ..live = [
        _order('C-1', CustomerLiveKind.takeaway, GuestOrderStatus.received),
      ];
    final hub = newTestHub(repository: repo);
    await _signIn(hub);
    await hub.liveOrders.refresh();
    repo.failing = true;
    await hub.liveOrders.refresh();
    expect(hub.liveOrders.orders, hasLength(1));
    hub.dispose();
  });

  testWidgets(
    'a counter order of the member shows in the bar and in the orders tab, and follows its status',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final repo = _ShopRepository();
      final hub = newTestHub(repository: repo);
      await pumpShell(tester, hub);
      await _signIn(hub);
      await tester.pumpAndSettle();
      expect(bar, findsNothing);

      repo.live = [
        _order('C-77', CustomerLiveKind.counter, GuestOrderStatus.received),
      ];
      await hub.liveOrders.refresh();
      await tester.pumpAndSettle();
      expect(bar, findsOneWidget);
      expect(find.textContaining('Đơn C-77'), findsOneWidget);
      expect(find.textContaining('Đã nhận đơn'), findsOneWidget);

      repo.live = [
        _order('C-77', CustomerLiveKind.counter, GuestOrderStatus.preparing),
      ];
      await hub.liveOrders.refresh();
      await tester.pumpAndSettle();
      expect(find.textContaining('Đang pha chế'), findsOneWidget);

      // A tap opens the orders, where the order is listed with where it was placed.
      await tester.tap(bar);
      await tester.pumpAndSettle();
      expect(bar, findsNothing);
      expect(find.byKey(const ValueKey('live-orders-section')), findsOneWidget);
      expect(find.text('Tại quầy'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('live-order-status-C-77')),
        findsOneWidget,
      );

      // Handed over: it leaves both.
      repo.live = const [];
      await hub.liveOrders.refresh();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('live-orders-section')), findsNothing);
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'a table order is not counted twice when the account lists it too',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final repo = _ShopRepository();
      final hub = newTestHub(repository: repo);
      await pumpShell(tester, hub);
      await _signIn(hub);
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      hub.orders.addToCart(CartItemFixture.drink(hub));
      await hub.orders.submit();
      await tester.pumpAndSettle();
      final code = hub.orders.orders.first.code;
      repo.live = [
        _order(code, CustomerLiveKind.table, GuestOrderStatus.received),
        _order('T-9', CustomerLiveKind.takeaway, GuestOrderStatus.ready),
      ];
      await hub.liveOrders.refresh();
      await tester.pumpAndSettle();
      expect(find.textContaining('+1 đơn khác'), findsOneWidget);
      expectNoFlutterError(tester);
    },
  );
}
