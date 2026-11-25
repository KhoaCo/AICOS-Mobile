import 'package:aicos_mobile/screens/customer/customer_order_detail_screen.dart';
import 'package:aicos_mobile/screens/customer/customer_history_screen.dart';
import 'package:aicos_mobile/screens/customer/customer_order_success_screen.dart';
import 'package:aicos_mobile/screens/customer/customer_vouchers_screen.dart';
import 'package:aicos_mobile/widgets/customer/customer_login_sheet.dart';
import 'package:aicos_mobile/widgets/customer/customer_profile_edit_sheet.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/customer/customer_demo_panel.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

/// Responsive matrix of the plan: every viewport x text scale x tab must render without a Flutter exception
/// (RenderFlex overflow included), with a table session and a cart so the busiest layouts are exercised.
void main() {
  for (final (name, size) in customerViewports) {
    for (final scale in customerTextScales) {
      testWidgets('all tabs fit at $name, text x$scale', (tester) async {
        setViewport(tester, size, scale: scale);
        final previous = FlutterError.onError!;
        FlutterError.onError = (details) {
          debugPrint('LAYOUT[$name x$scale]: ${details.toString()}');
          previous(details);
        };
        addTearDown(() => FlutterError.onError = previous);
        final hub = newTestHub();
        await pumpShell(tester, hub);
        await hub.context.scan('AICOS-DEMO-Q3-T05');
        hub.orders.addToCart(CartItemFixture.drink(hub));
        hub.orders.addToCart(
          CartItemFixture.drink(hub, id: 'p9', note: 'ít sữa, kem để riêng'),
        );
        await hub.orders.submit();
        hub.orders.addToCart(CartItemFixture.drink(hub, id: 'p2'));
        await tester.pumpAndSettle();
        for (final tab in CustomerTab.values) {
          await tapTab(tester, tab);
          expectNoFlutterError(tester);
        }
        // cart sheet on narrow screens
        await tapTab(tester, CustomerTab.menu);
        if (size.width < 840) {
          await tester.tap(find.byKey(const ValueKey('cart-bar')));
          await tester.pumpAndSettle();
          expectNoFlutterError(tester);
        }
      });
    }
  }

  // Sheets and detail screens of the order/bill flow (G5).
  for (final (name, size) in customerViewports) {
    for (final scale in customerTextScales) {
      testWidgets('order overlays fit at $name, text x$scale', (tester) async {
        setViewport(tester, size, scale: scale);
        final hub = newTestHub();
        await pumpShell(tester, hub, tab: CustomerTab.orders);
        await hub.context.scan('AICOS-DEMO-Q3-T05');
        hub.orders.addToCart(
          CartItemFixture.drink(hub, id: 'p9', note: 'ít sữa, kem để riêng'),
        );
        await hub.orders.submit();
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(Scaffold).first);
        showDemoPanel(context, hub);
        await tester.pumpAndSettle();
        expectNoFlutterError(tester);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        final repo = hub.demo!;
        repo.settleAtCounter(hub.context.session!.id);
        await tester.pumpAndSettle();
        for (final screen in [
          CustomerOrderSuccessScreen(
            hub: hub,
            order: hub.orders.lastSubmitted!,
            onTrack: () {},
            onHome: () {},
          ),
          CustomerOrderDetailScreen(
            hub: hub,
            orderId: hub.orders.orders.first.id,
          ),
        ]) {
          await tester.pumpWidget(
            MaterialApp(theme: AppTheme.light, home: screen),
          );
          await tester.pumpAndSettle();
          expectNoFlutterError(tester);
        }
      });
    }
  }

  // Customer account surfaces (G6/G7): sign-in sheet, profile with suggestions, vouchers, history, edit sheet.
  for (final (name, size) in customerViewports) {
    for (final scale in customerTextScales) {
      testWidgets('customer surfaces fit at $name, text x$scale', (
        tester,
      ) async {
        setViewport(tester, size, scale: scale);
        final hub = newTestHub();
        await pumpShell(tester, hub, tab: CustomerTab.profile);
        final context = tester.element(find.byType(Scaffold).first);
        showCustomerLogin(context, hub);
        await tester.pumpAndSettle();
        expectNoFlutterError(tester);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        await hub.context.login(
          CustomerDemoFixtures.customer.email,
          CustomerDemoFixtures.customerPassword,
        );
        await tester.pumpAndSettle();
        expectNoFlutterError(tester);
        for (final tab in [CustomerTab.notifications, CustomerTab.profile]) {
          await tapTab(tester, tab);
          expectNoFlutterError(tester);
        }
        showProfileEditSheet(context, hub.context);
        await tester.pumpAndSettle();
        expectNoFlutterError(tester);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        for (final screen in [
          CustomerVouchersScreen(hub: hub),
          CustomerHistoryScreen(hub: hub),
        ]) {
          await tester.pumpWidget(
            MaterialApp(theme: AppTheme.light, home: screen),
          );
          await tester.pumpAndSettle();
          expectNoFlutterError(tester);
        }
      });
    }
  }
}
