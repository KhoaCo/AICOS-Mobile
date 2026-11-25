import 'package:aicos_mobile/main.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/screens/customer/customer_vouchers_screen.dart';
import 'package:aicos_mobile/widgets/customer/customer_demo_panel.dart';
import 'package:aicos_mobile/widgets/customer/customer_login_sheet.dart';
import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/screens/customer/indoor_map_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'screenshot_support.dart';

/// Evidence run: `AICOS_SCREENSHOT_DIR=<dir> flutter test test/customer/customer_screenshots_test.dart`.
/// Images are rendered by the real widget tree with the real fonts (flutter test render, not a device screenshot).
/// Without the variable these tests only smoke-check the screens and write nothing.
const _phone = ('phone-390x844', Size(390, 844));
const _small = ('small-320x568', Size(320, 568));
const _tablet = ('tablet-800x1280', Size(800, 1280));
const _landscape = ('tablet-1280x800', Size(1280, 800));

void main() {
  setUpAll(loadAppFonts);

  testWidgets('G1 login with guest entry', (tester) async {
    setViewport(tester, _phone.$2);
    await tester.pumpWidget(captureBoundary(const AicosApp()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('guest-entry')));
    await tester.pumpAndSettle();
    await capture(tester, 'G1', 'login-guest-entry-${_phone.$1}');
  });

  for (final v in [_small, _phone, _tablet, _landscape]) {
    testWidgets('G1/G2 home ${v.$1}', (tester) async {
      setViewport(tester, v.$2);
      await pumpShell(tester, newTestHub());
      await capture(tester, 'G2', 'home-guest-${v.$1}');
    });
  }

  for (final v in [_small, _phone, _tablet]) {
    testWidgets('G2 menu ${v.$1}', (tester) async {
      setViewport(tester, v.$2);
      await pumpShell(tester, newTestHub(), tab: CustomerTab.menu);
      await capture(tester, 'G2', 'menu-${v.$1}');
    });
  }

  testWidgets('G2 menu options sheet', (tester) async {
    setViewport(tester, _phone.$2);
    await pumpShell(tester, newTestHub(), tab: CustomerTab.menu);
    await tester.tap(find.byKey(const ValueKey('product-p4')));
    await tester.pumpAndSettle();
    await capture(tester, 'G2', 'menu-options-${_phone.$1}');
  });

  testWidgets('G3 scan tab with Demo fixtures', (tester) async {
    setViewport(tester, _phone.$2);
    await pumpShell(tester, newTestHub(), tab: CustomerTab.scan);
    await capture(tester, 'G3', 'scan-fixtures-${_phone.$1}');
    final expired = find.byKey(const ValueKey('qr-AICOS-DEMO-EXPIRED'));
    await tester.ensureVisible(expired);
    await tester.pumpAndSettle();
    await tester.tap(expired);
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const PageStorageKey('customer-scan')),
      const Offset(0, 1500),
    );
    await tester.pumpAndSettle();
    await capture(tester, 'G3', 'scan-expired-error-${_phone.$1}');
  });

  testWidgets('G3 table context + cart sheet (phone)', (tester) async {
    setViewport(tester, _phone.$2);
    final hub = newTestHub();
    await pumpShell(tester, hub, tab: CustomerTab.menu);
    await hub.context.scan('AICOS-DEMO-Q3-T05');
    hub.orders.addToCart(CartItemFixture.drink(hub));
    hub.orders.addToCart(
      CartItemFixture.drink(hub, id: 'p9', note: 'ít sữa, kem để riêng'),
    );
    await tester.pumpAndSettle();
    await capture(tester, 'G3', 'menu-with-cart-bar-${_phone.$1}');
    await tester.tap(find.byKey(const ValueKey('cart-bar')));
    await tester.pumpAndSettle();
    await capture(tester, 'G3', 'cart-sheet-${_phone.$1}');
  });

  testWidgets('G3 menu with cart pane (tablet)', (tester) async {
    setViewport(tester, _landscape.$2);
    final hub = newTestHub();
    await pumpShell(tester, hub, tab: CustomerTab.menu);
    await hub.context.scan('AICOS-DEMO-Q3-T05');
    hub.orders.addToCart(CartItemFixture.drink(hub));
    await tester.pumpAndSettle();
    await capture(tester, 'G3', 'menu-cart-pane-${_landscape.$1}');
  });

  // ---- G4 indoor map ----------------------------------------------------------------------------------------------
  Future<void> openMap(WidgetTester tester, String code) async {
    final hub = newTestHub();
    await hub.start();
    final outcome = await hub.context.scan(code);
    if (outcome is ScanNeedsConfirm) hub.context.confirmScan(outcome);
    await tester.pumpWidget(
      captureBoundary(
        MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: IndoorMapScreen(key: UniqueKey(), hub: hub),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final v in [_small, _phone, _tablet, _landscape]) {
    testWidgets('G4 map here ${v.$1}', (tester) async {
      setViewport(tester, v.$2);
      await openMap(tester, 'AICOS-DEMO-Q3-T05');
      await tester.tap(find.byKey(const ValueKey('legend-wc')));
      await tester.pumpAndSettle();
      await capture(tester, 'G4', 'map-here-wc-${v.$1}');
    });
  }

  testWidgets('G4 map zoomed, floor 2 and missing position', (tester) async {
    setViewport(tester, _phone.$2);
    await openMap(tester, 'AICOS-DEMO-Q3-T14');
    await capture(tester, 'G4', 'map-floor2-here-${_phone.$1}');
    await tester.tap(find.byKey(const ValueKey('map-zoom-in')));
    await tester.tap(find.byKey(const ValueKey('map-zoom-in')));
    await tester.pumpAndSettle();
    await capture(tester, 'G4', 'map-zoom-${_phone.$1}');
    await openMap(tester, 'AICOS-DEMO-PN-B09');
    await capture(tester, 'G4', 'map-missing-position-${_phone.$1}');
  });

  // ---- G5 orders / bill ------------------------------------------------------------------------------------------
  for (final v in [_small, _phone, _tablet]) {
    testWidgets('G5 orders and bill ${v.$1}', (tester) async {
      setViewport(tester, v.$2);
      final hub = newTestHub();
      await pumpShell(tester, hub, tab: CustomerTab.orders);
      await capture(tester, 'G5', 'orders-empty-${v.$1}');
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      hub.orders.addToCart(CartItemFixture.drink(hub));
      hub.orders.addToCart(
        CartItemFixture.drink(hub, id: 'p9', note: 'ít sữa, kem để riêng'),
      );
      await hub.orders.submit();
      hub.orders.addToCart(CartItemFixture.drink(hub, id: 'p2'));
      await hub.orders.submit();
      hub.demo!.advanceOrder(hub.orders.orders.last.id);
      await tester.pumpAndSettle();
      await capture(tester, 'G5', 'orders-bill-rounds-${v.$1}');
    });
  }

  testWidgets('G3/G5 product page, cart sheet, success, orders, paid', (
    tester,
  ) async {
    setViewport(tester, _phone.$2);
    final hub = newTestHub();
    await pumpShell(tester, hub, tab: CustomerTab.menu);
    await hub.context.scan('AICOS-DEMO-Q3-T05');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('product-p4')));
    await tester.pumpAndSettle();
    await capture(tester, 'G5', 'options-sheet-${_phone.$1}');
    await tester.tap(find.text('Thêm vào giỏ'));
    await tester.pumpAndSettle();
    hub.orders.addToCart(CartItemFixture.drink(hub, id: 'p1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cart-bar')));
    await tester.pumpAndSettle();
    await capture(tester, 'G5', 'cart-sheet-${_phone.$1}');
    await tester.tap(find.byKey(const ValueKey('cart-submit')));
    await tester.pumpAndSettle();
    await capture(tester, 'G5', 'order-success-${_phone.$1}');
    await tester.tap(find.byKey(const ValueKey('order-success-track')));
    await tester.pumpAndSettle();
    await capture(tester, 'G5', 'orders-active-${_phone.$1}');
    hub.demo!.advanceAllOrders(hub.context.session!.id);
    await tester.pumpAndSettle();
    hub.demo!.settleAtCounter(hub.context.session!.id);
    await tester.pumpAndSettle();
    await capture(tester, 'G5', 'orders-paid-${_phone.$1}');
  });

  testWidgets('G5 demo panel', (tester) async {
    setViewport(tester, _phone.$2);
    final hub = newTestHub();
    await pumpShell(tester, hub, tab: CustomerTab.orders);
    await hub.context.scan('AICOS-DEMO-Q3-T05');
    hub.orders.addToCart(CartItemFixture.drink(hub));
    await hub.orders.submit();
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);
    showDemoPanel(context, hub);
    await tester.pumpAndSettle();
    await capture(tester, 'G5', 'demo-panel-${_phone.$1}');
  });

  // ---- G6 notifications --------------------------------------------------------------------------------------------
  for (final v in [_phone, _tablet]) {
    testWidgets('G6 notifications ${v.$1}', (tester) async {
      setViewport(tester, v.$2);
      final hub = newTestHub();
      await pumpShell(tester, hub, tab: CustomerTab.notifications);
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      hub.orders.addToCart(CartItemFixture.drink(hub));
      await hub.orders.submit();
      hub.demo!.advanceAllOrders(hub.context.session!.id);
      await tester.pumpAndSettle();
      await capture(tester, 'G6', 'notifications-guest-${v.$1}');
    });
  }

  // ---- G7 customer ---------------------------------------------------------------------------------------------------
  testWidgets('G7 guest profile, login sheet, customer profile, vouchers', (
    tester,
  ) async {
    setViewport(tester, _phone.$2);
    final hub = newTestHub();
    await pumpShell(tester, hub, tab: CustomerTab.profile);
    await capture(tester, 'G7', 'profile-guest-${_phone.$1}');
    final context = tester.element(find.byType(Scaffold).first);
    showCustomerLogin(context, hub);
    await tester.pumpAndSettle();
    await capture(tester, 'G7', 'login-sheet-${_phone.$1}');
    await tester.tap(find.byKey(const ValueKey('login-fill-demo')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('login-submit')));
    await tester.pumpAndSettle();
    await capture(tester, 'G7', 'profile-customer-${_phone.$1}');
    await tester.pumpWidget(
      captureBoundary(
        MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: CustomerVouchersScreen(hub: hub),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await capture(tester, 'G7', 'vouchers-${_phone.$1}');
  });

  testWidgets('G7 home as customer and profile on tablet', (tester) async {
    setViewport(tester, _tablet.$2);
    final hub = newTestHub();
    await hub.start();
    await hub.context.login(
      CustomerDemoFixtures.customer.email,
      CustomerDemoFixtures.customerPassword,
    );
    await pumpShell(tester, hub);
    await capture(tester, 'G7', 'home-customer-${_tablet.$1}');
    await tapTab(tester, CustomerTab.profile);
    await capture(tester, 'G7', 'profile-customer-${_tablet.$1}');
  });
}
