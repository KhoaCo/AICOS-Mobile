import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'table_ordering_fixtures.dart';

const _latte = Product(
  id: latteId,
  name: 'Latte',
  category: ProductCategory.other,
  price: 35000,
  description: '',
  icon: '☕',
  available: true,
  sizes: [],
  allowedToppingIds: [],
  backendOptions: true,
);
const _tea = Product(
  id: teaId,
  name: 'Trà đào',
  category: ProductCategory.other,
  price: 49000,
  description: '',
  icon: '🍑',
  available: true,
  sizes: [],
  allowedToppingIds: [],
  backendOptions: true,
);

CartItem _item(Product product, {int quantity = 1, String note = ''}) =>
    CartItem(
      id: 'local',
      product: product,
      size: const ProductSize(name: '', extraPrice: 0),
      quantity: quantity,
      toppings: const [],
      note: note,
    );

Future<(FakeTableBackend, CustomerHub)> _seated() async {
  final backend = FakeTableBackend();
  var n = 0;
  final hub = CustomerHub(
    repository: backend.repository(),
    newKey: () => 'op-test-key-${++n}',
  );
  await hub.start();
  final outcome = await hub.context.scan('https://shop.example/q/$tableToken');
  expect(outcome, isA<ScanAccepted>());
  await pumpEventQueue();
  return (backend, hub);
}

void main() {
  test('the capabilities decide: shared cart on, private cart off', () async {
    final (backend, hub) = await _seated();
    addTearDown(hub.dispose);
    expect(hub.repository.capabilities.sharedCart, isTrue);
    expect(hub.orders.sharedMode, isTrue);
    expect(hub.context.canOrder, isTrue);
    expect(hub.orders.cart, isEmpty);
    expect(backend.requestsTo('/capabilities'), isNotEmpty);
  });

  test('a server that cannot do it keeps ordering off', () async {
    final backend = FakeTableBackend()
      ..capabilities = {
        'idempotentCheckout': true,
        'cartVersion': true,
        'orderByKey': true,
        'cartUpsert': true,
        'guestBillLater': false,
      };
    final hub = CustomerHub(repository: backend.repository());
    addTearDown(hub.dispose);
    await hub.start();
    expect(hub.repository.capabilities.scan, isFalse);
    expect(hub.orders.sharedMode, isFalse);
  });

  group('the cart belongs to the table', () {
    test(
      'adding goes to the server and the cart shows what the server holds',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        expect(
          await hub.orders.addItem(_item(_latte, quantity: 2)),
          AddResult.added,
        );
        expect(backend.cartQuantities, {latteId: 2});
        expect(hub.orders.cartCount, 2);
        expect(hub.orders.cartTotal, 70000);
        expect(hub.orders.cart.single.product.name, 'Latte');
        expect(hub.orders.cartVersion, isNotEmpty);
        expect(hub.orders.cartNotice, isNull);
      },
    );

    test(
      'the same choice adds up and a repeated request never doubles',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        await hub.orders.addItem(_item(_latte));
        expect(backend.cartQuantities, {latteId: 2});
        // Absolute quantities: every write says "the quantity is N", so a retry is harmless.
        final writes = backend
            .requestsTo('/qr/cart/items', 'PUT')
            .map((r) => r.body)
            .toList();
        expect(writes.first, contains('"quantity":1'));
        expect(writes.last, contains('"quantity":2'));
      },
    );

    test(
      'what another phone put in the cart is kept, not overwritten',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        backend.otherPhoneSets(latteId, 5); // the other phone made it 5
        backend.otherPhoneSets(teaId, 3);
        await hub.orders.addItem(
          _item(_latte),
        ); // this phone adds one more: 5 + 1, tea untouched
        expect(backend.cartQuantities, {latteId: 6, teaId: 3});
        expect(hub.orders.cartCount, 9);
        expect(
          hub.orders.cart.map((i) => i.product.name),
          containsAll(['Latte', 'Trà đào']),
        );
      },
    );

    test('quantities change and lines are removed on the server', () async {
      final (backend, hub) = await _seated();
      addTearDown(hub.dispose);
      await hub.orders.addItem(_item(_tea, quantity: 2));
      final line = hub.orders.cart.single;
      expect(await hub.orders.setQuantity(line.id, 3), isTrue);
      expect(backend.cartQuantities, {teaId: 3});
      expect(await hub.orders.setQuantity(line.id, 0), isTrue);
      expect(backend.cartQuantities, isEmpty);
      expect(hub.orders.cart, isEmpty);
    });

    test('editing a line replaces it without losing the guest item', () async {
      final (backend, hub) = await _seated();
      addTearDown(hub.dispose);
      await hub.orders.addItem(_item(_latte, note: 'ít đá'));
      final line = hub.orders.cart.single;
      expect(
        await hub.orders.editItem(line.id, _item(_latte, note: 'nhiều đá')),
        isTrue,
      );
      expect(backend.cartQuantities, {latteId: 1});
      expect(hub.orders.cart.single.note, 'nhiều đá');
    });

    test(
      'a refused change is explained and leaves the cart as it was',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        backend.failNext(
          '/qr/cart/items',
          status: 422,
          code: 'qr.item_unavailable',
        );
        final result = await hub.orders.addItem(_item(_tea));
        expect(result, AddResult.failed);
        expect(hub.orders.cartNotice, contains('không còn bán'));
        expect(backend.cartQuantities, {latteId: 1});
        expect(hub.orders.cartCount, 1);
      },
    );

    test('refreshing shows what the other phone did', () async {
      final (backend, hub) = await _seated();
      addTearDown(hub.dispose);
      await hub.orders.addItem(_item(_latte));
      final before = hub.orders.cartVersion;
      backend.otherPhoneSets(teaId, 2);
      await hub.orders.refreshCart();
      expect(hub.orders.cartCount, 3);
      expect(hub.orders.cartVersion, isNot(before));
    });
  });

  group('checkout', () {
    test(
      'sends the reviewed cart version and key, then the cart is empty and the order is on the bill',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte, quantity: 2));
        final reviewed = hub.orders.cartVersion;
        hub.orders.setOrderNote('ít đường');
        final order = await hub.orders.submit();
        expect(order, isNotNull);
        final request = backend.requestsTo('/qr/checkout').single;
        expect(request.headers['Idempotency-Key'], 'op-test-key-1');
        expect(request.body, contains('"cartVersion":"$reviewed"'));
        expect(request.body, contains('"note":"ít đường"'));
        expect(hub.orders.cart, isEmpty);
        expect(hub.orders.cartCount, 0);
        expect(hub.orders.submitState, SubmitState.idle);
        expect(hub.orders.orders.single.code, 'AIC-1001');
        expect(hub.orders.bill!.total, 70000);
        expect(backend.orders, hasLength(1));
      },
    );

    test('two taps at once make one order', () async {
      final (backend, hub) = await _seated();
      addTearDown(hub.dispose);
      await hub.orders.addItem(_item(_latte));
      final results = await Future.wait([
        hub.orders.submit(),
        hub.orders.submit(),
      ]);
      expect(results.where((o) => o != null), hasLength(1));
      expect(backend.orders, hasLength(1));
    });

    test(
      'a cart that another phone changed after it was reviewed is not ordered: it is shown again',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        backend.otherPhoneSets(
          teaId,
          3,
        ); // the other phone adds a drink while this guest reads the cart
        expect(await hub.orders.submit(), isNull);
        expect(hub.orders.submitState, SubmitState.failed);
        expect(hub.orders.submitError, contains('vừa thay đổi'));
        expect(
          backend.orders,
          isEmpty,
          reason: 'nothing the guest did not see was ordered',
        );
        expect(
          hub.orders.cartCount,
          4,
          reason: 'the cart now shows both phones',
        );
        // After looking at it, the guest orders again: a new key, because the cart is a different cart.
        final order = await hub.orders.submit();
        expect(order, isNotNull);
        expect(
          backend
              .requestsTo('/qr/checkout')
              .map((r) => r.headers['Idempotency-Key'])
              .toList(),
          ['op-test-key-1', 'op-test-key-2'],
        );
        expect(backend.orders, hasLength(1));
      },
    );

    test(
      'a lost answer is recovered by the key and never ordered twice',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        backend.loseNextCheckoutAnswer = true;
        expect(await hub.orders.submit(), isNull);
        expect(hub.orders.submitState, SubmitState.unknown);
        expect(
          hub.orders.cartEditable,
          isFalse,
          reason: 'frozen until the outcome is known',
        );
        final recovered = await hub.orders.submit();
        expect(recovered, isNotNull);
        expect(recovered!.code, 'AIC-1001');
        expect(backend.orders, hasLength(1));
        expect(backend.requestsTo('/orders/by-key'), hasLength(1));
        expect(hub.orders.cart, isEmpty);
      },
    );

    test(
      'an order still being saved stays unknown until the server has it',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        backend.loseNextCheckoutAnswer = true;
        await hub.orders.submit();
        backend.pendingLookup = true;
        expect(await hub.orders.submit(), isNull);
        expect(hub.orders.submitState, SubmitState.unknown);
        expect(
          backend.orders,
          hasLength(1),
          reason: 'no second order while it is pending',
        );
        backend.pendingLookup = false;
        expect(await hub.orders.submit(), isNotNull);
        expect(backend.orders, hasLength(1));
      },
    );

    test(
      'a server error leaves the outcome unknown and the retry finds the same order',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        backend.failNext(
          '/qr/checkout',
          status: 503,
          code: 'dependency_unavailable',
        );
        expect(await hub.orders.submit(), isNull);
        expect(hub.orders.submitState, SubmitState.unknown);
        expect(await hub.orders.submit(), isNotNull);
        expect(backend.orders, hasLength(1));
      },
    );

    test(
      'a table that is being paid refuses another round and keeps the cart',
      () async {
        final (backend, hub) = await _seated();
        addTearDown(hub.dispose);
        await hub.orders.addItem(_item(_latte));
        backend.frozen = true;
        expect(await hub.orders.submit(), isNull);
        expect(hub.orders.submitState, SubmitState.failed);
        expect(hub.orders.submitError, contains('thanh toán'));
        expect(backend.cartQuantities, {latteId: 1});
        expect(backend.orders, isEmpty);
      },
    );

    test('an empty cart sends nothing', () async {
      final (backend, hub) = await _seated();
      addTearDown(hub.dispose);
      expect(await hub.orders.submit(), isNull);
      expect(backend.requestsTo('/qr/checkout'), isEmpty);
    });
  });

  test(
    'later rounds are further orders and the bill adds them up; the guest never pays',
    () async {
      final (backend, hub) = await _seated();
      addTearDown(hub.dispose);
      await hub.orders.addItem(_item(_latte));
      await hub.orders.submit();
      await hub.orders.addItem(_item(_tea, quantity: 2));
      await hub.orders.submit();
      backend.orders[0]['status'] = 'Preparing';
      await hub.orders.refresh();
      final bill = hub.orders.bill!;
      expect(bill.orders.map((o) => o.round), [1, 2]);
      expect(bill.orders.first.status, GuestOrderStatus.preparing);
      expect(bill.total, 35000 + 98000);
      expect(bill.attempt, isNull);
      expect(
        backend.paths.any(
          (p) => p.contains('payment') || p.contains('bill-request'),
        ),
        isFalse,
      );
    },
  );
}
