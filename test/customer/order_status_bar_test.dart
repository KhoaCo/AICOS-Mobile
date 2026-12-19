import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

/// The bar above the navigation that follows the drinks being made across the tabs.
void main() {
  final bar = find.byKey(const ValueKey('order-status-bar'));

  testWidgets('there is no bar before an order, and it follows the status', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final hub = newTestHub();
    await pumpShell(tester, hub);
    expect(bar, findsNothing);

    await hub.context.scan('AICOS-DEMO-Q3-T05');
    hub.orders.addToCart(CartItemFixture.drink(hub));
    await hub.orders.submit();
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);
    expect(find.textContaining('Đã nhận đơn'), findsOneWidget);

    hub.demo!.advanceAllOrders(hub.context.session!.id);
    await tester.pumpAndSettle();
    expect(find.textContaining('Đang pha chế'), findsOneWidget);
    hub.demo!.advanceAllOrders(hub.context.session!.id);
    await tester.pumpAndSettle();
    expect(find.textContaining('Đã pha xong'), findsOneWidget);
    expectNoFlutterError(tester);
  });

  testWidgets(
    'it shows on the other tabs, not on scan or orders, and a tap opens the orders',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      hub.orders.addToCart(CartItemFixture.drink(hub));
      await hub.orders.submit();
      await tester.pumpAndSettle();

      for (final tab in [CustomerTab.menu, CustomerTab.profile]) {
        await tapTab(tester, tab);
        expect(bar, findsOneWidget, reason: tab.name);
      }
      await tapTab(tester, CustomerTab.scan);
      expect(bar, findsNothing);
      await tapTab(tester, CustomerTab.home);
      await tester.tap(bar);
      await tester.pumpAndSettle();
      expect(bar, findsNothing, reason: 'the orders tab shows them already');
      expect(find.byKey(const ValueKey('customer-tab-orders')), findsOneWidget);
      expectNoFlutterError(tester);
    },
  );

  testWidgets('a served order takes the bar away', (tester) async {
    setViewport(tester, const Size(390, 844));
    final hub = newTestHub();
    await pumpShell(tester, hub);
    await hub.context.scan('AICOS-DEMO-Q3-T05');
    hub.orders.addToCart(CartItemFixture.drink(hub));
    await hub.orders.submit();
    await tester.pumpAndSettle();
    expect(bar, findsOneWidget);
    for (var i = 0; i < 3; i++) {
      hub.demo!.advanceAllOrders(hub.context.session!.id);
    }
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    expectNoFlutterError(tester);
  });
}
