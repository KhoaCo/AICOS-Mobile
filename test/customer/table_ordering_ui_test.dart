import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

CustomerHub _hub(FakeTableBackend backend, {String? scanned}) {
  var n = 0;
  final hub = CustomerHub(
    repository: backend.repository(),
    newKey: () => 'op-ui-key-${++n}',
  );
  hub.scanLauncher = (_) async => scanned;
  // Leaving the table stops the live watcher; a widget test may not end with timers still running.
  addTearDown(() => hub.repository.watchSession(null));
  return hub;
}

CartItem _drink(CustomerHub hub, {int quantity = 1}) {
  final product = hub.catalog.productById('p1')!;
  return CartItem(
    id: '',
    product: product,
    size: product.sizes.isNotEmpty
        ? product.sizes.first
        : const ProductSize(name: '', extraPrice: 0),
    quantity: quantity,
    toppings: const [],
  );
}

Future<void> _add(CustomerHub hub, {int quantity = 1}) async => expect(
  await hub.orders.addItem(_drink(hub, quantity: quantity)),
  AddResult.added,
  reason:
      '${hub.orders.cartNotice} / session ${hub.context.session?.id} / canOrder ${hub.context.canOrder} / caps ${hub.repository.capabilities.sharedCart}',
);

Future<void> _seat(WidgetTester tester, CustomerHub hub) async {
  await hub.context.scan(tableToken);
  await tester.pumpAndSettle();
}

void main() {
  group('scan tab', () {
    testWidgets('the camera button reads the table QR and seats the guest', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend, scanned: 'https://shop.example/q/$tableToken');
      await pumpShell(tester, hub, tab: CustomerTab.scan);
      expect(find.byKey(const ValueKey('scan-camera')), findsOneWidget);
      expect(find.text('DEMO'), findsNothing);
      expect(find.byKey(const ValueKey('qr-AICOS-DEMO-Q3-T05')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('scan-camera')));
      await tester.pumpAndSettle();
      expect(hub.context.session?.tableCode, 'A05');
      // Straight to the menu, which says exactly where the guest is: table, area and branch.
      expect(
        find.text('Bàn A05 · Tầng trệt · AICOS Hồ Con Rùa'),
        findsOneWidget,
        reason: 'the menu header names table, area and branch',
      );
      expect(find.text('Menu'), findsWidgets);
      expect(find.textContaining('Đã nhận bàn A05'), findsOneWidget);
      expect(find.textContaining('Chọn món để đặt'), findsOneWidget);
      expect(
        backend.requestsTo('/qr/scan').single.body,
        '{"qrToken":"$tableToken"}',
        reason: 'the token only, never the URL',
      );
      expectNoFlutterError(tester);
    });

    testWidgets('backing out of the camera changes nothing', (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.scan);
      await tester.tap(find.byKey(const ValueKey('scan-camera')));
      await tester.pumpAndSettle();
      expect(hub.context.session, isNull);
      expect(backend.requestsTo('/qr/scan'), isEmpty);
      expect(find.byKey(const ValueKey('scan-error')), findsNothing);
    });

    testWidgets(
      'a table the server does not know is explained and nothing is kept',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final backend = FakeTableBackend();
        final hub = _hub(backend, scanned: 'f' * 32);
        await pumpShell(tester, hub, tab: CustomerTab.scan);
        await tester.tap(find.byKey(const ValueKey('scan-camera')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('scan-error')), findsOneWidget);
        expect(find.textContaining('không phải của AICOS'), findsOneWidget);
        expect(hub.context.session, isNull);
      },
    );

    testWidgets('a code typed or pasted goes through the same check', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.scan);
      await tester.enterText(
        find.byKey(const ValueKey('scan-code')),
        'https://shop.example/q/$tableToken',
      );
      await tester.tap(find.byKey(const ValueKey('scan-submit')));
      await tester.pumpAndSettle();
      expect(hub.context.session?.tableCode, 'A05');
    });

    testWidgets('Demo has no camera button and keeps its labelled fixtures', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub, tab: CustomerTab.scan);
      expect(find.byKey(const ValueKey('scan-camera')), findsNothing);
      expect(find.text('DEMO'), findsWidgets);
    });
  });

  group('the cart of the table', () {
    testWidgets(
      'title, hint, lines from the server, edits on the server, order sent with the key',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final backend = FakeTableBackend();
        final hub = _hub(backend);
        await pumpShell(tester, hub);
        await _seat(tester, hub);
        await _add(hub);
        await tester.pumpAndSettle();
        await tapTab(
          tester,
          CustomerTab.menu,
        ); // the cart bar lives on the Menu and Orders tabs
        await tester.tap(find.byKey(const ValueKey('cart-bar')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('cart-title')), findsOneWidget);
        expect(find.text('Giỏ hàng của bàn'), findsOneWidget);
        expect(find.byKey(const ValueKey('cart-shared-hint')), findsOneWidget);
        expect(find.text('Phin Sữa Đá Đậm Vị'), findsWidgets);
        final lineId = hub.orders.cart.single.id;
        await tester.tap(find.byKey(ValueKey('cart-inc-$lineId')));
        await tester.pumpAndSettle();
        expect(backend.cartQuantities, {'p1': 2});
        // Another phone puts a drink in the same cart: the screen shows it after a refresh.
        backend.otherPhoneSets(teaId, 1);
        await hub.orders.refreshCart();
        await tester.pumpAndSettle();
        expect(find.text('Trà đào'), findsWidgets);
        await tester.ensureVisible(find.byKey(const ValueKey('cart-submit')));
        await tester.tap(find.byKey(const ValueKey('cart-submit')));
        await tester.pumpAndSettle();
        expect(backend.orders, hasLength(1));
        expect(
          backend.requestsTo('/qr/checkout').single.headers['Idempotency-Key'],
          'op-ui-key-1',
        );
        expect(find.textContaining('Đặt món thành công'), findsOneWidget);
        expectNoFlutterError(tester);
      },
    );

    testWidgets('a refused change shows the reason inside the cart', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub);
      await _seat(tester, hub);
      await _add(hub);
      await tester.pumpAndSettle();
      await tapTab(
        tester,
        CustomerTab.menu,
      ); // the cart bar lives on the Menu and Orders tabs
      await tester.tap(find.byKey(const ValueKey('cart-bar')));
      await tester.pumpAndSettle();
      backend.failNext(
        '/qr/cart/items',
        status: 409,
        code: 'qr.session_closed',
      );
      await tester.tap(
        find.byKey(ValueKey('cart-inc-${hub.orders.cart.single.id}')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('cart-notice')), findsOneWidget);
      expect(find.textContaining('quét lại'), findsWidgets);
      expect(backend.cartQuantities, {
        'p1': 1,
      }, reason: 'the cart is as it was');
    });
  });

  group('responsive', () {
    for (final (name, size, scale) in [
      ('320x568 text x2.0', const Size(320, 568), 2.0),
      ('390x844 text x1.3', const Size(390, 844), 1.3),
      ('844x390 text x1.0', const Size(844, 390), 1.0),
      ('1280x800 text x1.0', const Size(1280, 800), 1.0),
    ]) {
      testWidgets('scan tab and cart fit at $name', (tester) async {
        setViewport(tester, size, scale: scale);
        final backend = FakeTableBackend();
        final hub = _hub(backend);
        await pumpShell(tester, hub, tab: CustomerTab.scan);
        expectNoFlutterError(tester);
        await _seat(tester, hub);
        await hub.orders.addItem(_drink(hub, quantity: 3));
        backend.failNext(
          '/qr/cart/items',
          status: 422,
          code: 'qr.item_unavailable',
        );
        await hub.orders.addItem(_drink(hub));
        await tester.pumpAndSettle();
        expectNoFlutterError(tester);
        await tapTab(tester, CustomerTab.menu);
        expectNoFlutterError(tester);
        final bar = find.byKey(const ValueKey('cart-bar'));
        if (bar.evaluate().isNotEmpty) {
          await tester.tap(bar);
          await tester.pumpAndSettle();
          expectNoFlutterError(tester);
        }
      });
    }
  });

  group('live status chip on the orders tab', () {
    testWidgets('says whether the orders follow the kitchen by themselves', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.orders);
      await _seat(tester, hub);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      const chip = ValueKey('orders-live-status');
      expect(find.byKey(chip), findsOneWidget);
      expect(find.text('Trạng thái đơn tự cập nhật'), findsOneWidget);

      backend.channels.last.drop();
      await tester.pumpAndSettle();
      expect(find.textContaining('Mất kết nối trực tiếp'), findsOneWidget);

      backend.channels.last.back();
      await tester.pumpAndSettle();
      expect(find.text('Trạng thái đơn tự cập nhật'), findsOneWidget);
      expectNoFlutterError(tester);
    });

    testWidgets('Demo shows no chip', (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub, tab: CustomerTab.orders);
      expect(find.byKey(const ValueKey('orders-live-status')), findsNothing);
    });
  });
}
