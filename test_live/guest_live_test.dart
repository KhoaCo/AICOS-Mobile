// Live check of the guest app's real code (repository, controllers) against a real gateway. NOT part of `flutter test`: it only runs when
// it is given an address, and it must only ever be given an ISOLATED test stack (it scans a table, fills a cart and sends an order).
//
//   flutter test test_live/guest_live_test.dart ^
//     --dart-define=GE_BASE=http://127.0.0.1:18090 --dart-define=GE_TENANT=<tenant code> ^
//     --dart-define=GE_QR_A=<printed QR of table A> --dart-define=GE_QR_B=<printed QR of table B>
//
// Table A is used by two "phones" (two repositories, as two guests at one table); table B for a second round trip with a dead connection.
import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _base = String.fromEnvironment('GE_BASE');
const _tenant = String.fromEnvironment('GE_TENANT');
const _qrA = String.fromEnvironment('GE_QR_A');

CustomerHub _phone() {
  var n = 0;
  final stamp = DateTime.now().microsecondsSinceEpoch;
  return CustomerHub(
    repository: MainCustomerRepository(
      MainBackendClient(baseUrl: Uri.parse(_base), client: http.Client()),
      tenantCode: _tenant,
    ),
    newKey: () => 'live-$stamp-${++n}',
  );
}

CartItem _item(Product product, int quantity) => CartItem(
  id: '',
  product: product,
  size: product.sizes.isNotEmpty
      ? product.sizes.first
      : const ProductSize(name: '', extraPrice: 0),
  quantity: quantity,
  toppings: const [],
);

Future<void> _until(bool Function() ready, String what) async {
  for (var i = 0; i < 60 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ready(), isTrue, reason: 'timed out waiting for $what');
}

void main() {
  final skip = (_base.isEmpty || _tenant.isEmpty || _qrA.isEmpty)
      ? 'give GE_BASE, GE_TENANT and GE_QR_A (an isolated stack only)'
      : null;

  test(
    'real gateway: capabilities, branches, menu, scan, shared cart, order once, replay, bill',
    skip: skip,
    () async {
      final a = _phone();
      addTearDown(a.dispose);
      await a.start();
      final caps = a.repository.capabilities;
      expect(
        [caps.scan, caps.cart, caps.orders, caps.sharedCart],
        everyElement(isTrue),
        reason: 'the server must say it can do table ordering',
      );
      expect(a.context.branches, isNotEmpty);
      await _until(() => a.catalog.products.isNotEmpty, 'the real menu');
      final product = a.catalog.products.first;

      // Scan with the QR exactly as printed on the table (a URL), through the real server.
      final outcome = await a.context.scan(_qrA);
      expect(outcome, isA<ScanAccepted>(), reason: '$outcome');
      expect(a.context.canOrder, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      // The cart belongs to the table: a second phone at the same table sees what the first one adds.
      expect(await a.orders.addItem(_item(product, 2)), AddResult.added);
      expect(a.orders.cartCount, 2);
      expect(a.orders.cartTotal, product.price * 2);
      final b = _phone();
      addTearDown(b.dispose);
      await b.start();
      expect(await b.context.scan(_qrA), isA<ScanAccepted>());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await b.orders.refreshCart();
      expect(
        b.orders.cartCount,
        2,
        reason: 'the second phone sees the table cart',
      );
      expect(b.orders.cartVersion, a.orders.cartVersion);

      // Phone B changes it; phone A orders without having seen the change: the server refuses, nothing is ordered.
      expect(await b.orders.addItem(_item(product, 1)), AddResult.added);
      expect(b.orders.cartCount, 3);
      expect(await a.orders.submit(), isNull);
      expect(a.orders.submitError, contains('vừa thay đổi'));
      expect(a.orders.orders, isEmpty);
      expect(a.orders.cartCount, 3, reason: 'A now sees the real cart');

      // A looks at it and orders: one order, the cart is empty, the order is on the bill, and a replay of the same key is the same order.
      final order = await a.orders.submit();
      expect(order, isNotNull, reason: a.orders.submitError);
      expect(order!.lines.fold<int>(0, (n, l) => n + l.quantity), 3);
      expect(a.orders.cart, isEmpty);
      final session = a.context.session!;
      final replay = await a.repository.submitOrder(
        session: session,
        operationKey: order.operationKey,
        lines: const [],
      );
      expect(replay.id, order.id, reason: 'the same key is the same order');
      final found = await a.repository.findOrderByKey(
        session.id,
        order.operationKey,
      );
      expect(found?.id, order.id);
      await a.orders.refresh();
      expect(a.orders.orders, hasLength(1), reason: 'no second order was made');
      expect(a.orders.bill!.total, product.price * 3);
      expect(a.orders.bill!.attempt, isNull, reason: 'the guest never pays');
      // The other phone no longer has that cart.
      await b.orders.refreshCart();
      expect(b.orders.cartCount, 0);
    },
  );
}
