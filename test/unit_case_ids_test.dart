import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/controllers/customer/pickup_controller.dart';
import 'package:aicos_mobile/models/customer/ai_models.dart';
import 'package:aicos_mobile/models/customer/pickup_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/demo_pickup_repository.dart';
import 'package:aicos_mobile/utils/ai_chat_grounding.dart';
import 'package:aicos_mobile/utils/ai_menu_mapper.dart';
import 'package:aicos_mobile/utils/payment_checkout_urls.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer/customer_test_support.dart';
import 'customer/table_ordering_fixtures.dart';

// Approved Test Case IDs MOB-*. Oracle: SOURCE CONTRACT / current source behaviour.

Product _product(String id, {bool backend = false}) => Product(
  id: id,
  name: 'Latte $id',
  category: ProductCategory.coffee,
  price: 30000,
  description: '',
  icon: '☕',
  available: true,
  sizes: const [],
  allowedToppingIds: const [],
  backendOptions: backend,
);

CartItem _item(String productId, {int quantity = 1, String note = '', bool backend = false}) => CartItem(
  id: 'local',
  product: _product(productId, backend: backend),
  size: const ProductSize(name: '', extraPrice: 0),
  quantity: quantity,
  toppings: const [],
  note: note,
);

CreateOrderController _controller() => CreateOrderController(useDynamicCategories: true);

List<(String, int)> _lines(List<CartItem> cart) => [for (final i in cart) (i.id, i.quantity)];

Future<CustomerHub> _demoHub({bool scan = true}) async {
  final hub = newTestHub();
  addTearDown(hub.dispose);
  await hub.start();
  if (scan) {
    await hub.context.scan('AICOS-DEMO-Q3-T05');
    await pumpEventQueue();
  }
  return hub;
}

Future<(FakeTableBackend, CustomerHub)> _sharedHub() async {
  final backend = FakeTableBackend();
  var n = 0;
  final hub = CustomerHub(repository: backend.repository(), newKey: () => 'op-${++n}');
  addTearDown(hub.dispose);
  await hub.start();
  await hub.context.scan('https://shop.example/q/$tableToken');
  await pumpEventQueue();
  return (backend, hub);
}

PickupController _pickup() {
  DateTime now() => DateTime(2026, 11, 25, 10);
  final scenario = DemoCustomerScenario();
  late final CustomerHub hub;
  hub = CustomerHub(
    repository: DemoCustomerRepository(clock: now, scenario: scenario),
    pickupRepository: DemoPickupRepository(clock: now, scenario: scenario, signedIn: () => hub.context.identity != null),
    clock: now,
  );
  addTearDown(hub.dispose);
  return hub.pickup!;
}

PickupSlot _slot(int minute, {bool available = true}) => PickupSlot(
  start: DateTime(2026, 11, 25, 10, minute),
  end: DateTime(2026, 11, 25, 10, minute + 5),
  capacity: 5,
  booked: 0,
  locked: false,
  available: available,
);

AiMenuItem _menu(String name, {String? category, String? description}) =>
    AiMenuItem(id: name, name: name, price: 30000, category: category, description: description);

List<String> _suggest(String question, List<AiMenuItem> menu) => [
  for (final s in groundAiReply(question: question, reply: 'ok', suggestions: const [], menu: menu).suggestions) s.name,
];

void main() {
  group('MD-UT-01 CreateOrderController.addItem', () {
    test('MOB-CART-001 [N] a unique item is accepted and appears in the cart', () {
      final c = _controller();
      expect(c.addItem(_item('a')), isTrue);
      expect(_lines(c.cart), [('cart_1', 1)]);
      expect(c.cartError, isNull);
    });

    test('MOB-CART-002 [N] the same choice merges into one line', () {
      final c = _controller()..addItem(_item('a', quantity: 2));
      expect(c.addItem(_item('a', quantity: 3)), isTrue);
      expect(_lines(c.cart), [('cart_1', 5)]);
    });

    test('MOB-CART-003 [B] 99 cups and 50 lines are accepted, one more is refused', () {
      final c = _controller();
      expect(c.addItem(_item('a', quantity: 99)), isTrue);
      expect(c.addItem(_item('a')), isFalse);
      for (var i = 0; i < 49; i++) {
        expect(c.addItem(_item('p$i')), isTrue);
      }
      expect(c.cart, hasLength(50));
      expect(c.addItem(_item('one-more')), isFalse);
      expect(c.cart, hasLength(50));
    });

    test('MOB-CART-004 [A] a rejected item returns false and leaves the cart as it was', () {
      final c = _controller()..addItem(_item('a'));
      expect(c.addItem(_item('b', quantity: 100)), isFalse);
      expect(_lines(c.cart), [('cart_1', 1)]);
      expect(c.cartError, isNotNull);
      expect(c.addItem(_item('b')), isTrue);
      expect(c.cart.last.id, 'cart_2');
    });
  });

  group('MD-UT-02 CreateOrderController.updateItem', () {
    test('MOB-CART-005 [N] an existing line is replaced and keeps its ID', () {
      final c = _controller()..addItem(_item('a'));
      expect(c.updateItem('cart_1', _item('b', quantity: 4)), isTrue);
      expect(_lines(c.cart), [('cart_1', 4)]);
      expect(c.cart.single.product.id, 'b');
    });

    test('MOB-CART-006 [A] an unknown ID returns false and changes nothing', () {
      final c = _controller()..addItem(_item('a'));
      expect(c.updateItem('cart_9', _item('b')), isFalse);
      expect(_lines(c.cart), [('cart_1', 1)]);
      expect(c.cart.single.product.id, 'a');
    });

    test('MOB-CART-007 [B] a replacement merges with a same-choice line; a refused merge keeps the cart', () {
      final c = _controller()
        ..addItem(_item('a', quantity: 2))
        ..addItem(_item('b', quantity: 3));
      expect(c.updateItem('cart_2', _item('a', quantity: 4)), isTrue);
      expect(_lines(c.cart), [('cart_1', 6)]);
      c.addItem(_item('b'));
      final before = _lines(c.cart);
      expect(c.updateItem(c.cart.last.id, _item('a', quantity: 94)), isFalse);
      expect(_lines(c.cart), before);
    });
  });

  group('MD-UT-03 CustomerOrderController.addItem', () {
    test('MOB-CART-008 [N] local mode adds to the phone cart; shared mode adds to the server line', () async {
      final demo = await _demoHub();
      expect(demo.orders.sharedMode, isFalse);
      expect(await demo.orders.addItem(_item('p1')), AddResult.added);
      expect(demo.orders.cartCount, 1);

      final (backend, hub) = await _sharedHub();
      expect(hub.orders.sharedMode, isTrue);
      expect(await hub.orders.addItem(_item(latteId, backend: true)), AddResult.added);
      expect(await hub.orders.addItem(_item(latteId, quantity: 2, backend: true)), AddResult.added);
      expect(backend.cartQuantities, {latteId: 3});
    });

    test('MOB-CART-009 [A] not scanned, locked and a refused change have their own results', () async {
      final idle = await _demoHub(scan: false);
      expect(await idle.orders.addItem(_item('p1')), AddResult.notScanned);

      final (backend, hub) = await _sharedHub();
      hub.orders.submitState = SubmitState.unknown;
      expect(await hub.orders.addItem(_item(latteId, backend: true)), AddResult.locked);
      hub.orders.submitState = SubmitState.idle;
      backend.failNext('/cart/items', status: 500);
      expect(await hub.orders.addItem(_item(latteId, backend: true)), AddResult.failed);
      expect(backend.cartQuantities, isEmpty);
    });

    test('MOB-CART-010 [B] a merged quantity stops at 99', () async {
      final demo = await _demoHub();
      await demo.orders.addItem(_item('p1', quantity: 98));
      await demo.orders.addItem(_item('p1'));
      expect(demo.orders.cartCount, 99);
      await demo.orders.addItem(_item('p1', quantity: 5));
      expect(demo.orders.cartCount, 99);

      final (backend, hub) = await _sharedHub();
      await hub.orders.addItem(_item(latteId, quantity: 98, backend: true));
      expect(await hub.orders.addItem(_item(latteId, quantity: 5, backend: true)), AddResult.added);
      expect(backend.cartQuantities, {latteId: 99});
    });
  });

  group('MD-UT-07 PickupController.chooseSlot', () {
    test('MOB-PICKUP-001 [N] an available slot is selected and listeners are told', () {
      final p = _pickup();
      var told = 0;
      p.addListener(() => told++);
      expect(p.chooseSlot(_slot(15)), isTrue);
      expect(p.selectedSlot, DateTime(2026, 11, 25, 10, 15));
      expect(told, 1);
    });

    test('MOB-PICKUP-002 [A] an unavailable slot or a frozen cart keeps the earlier choice', () {
      final p = _pickup()..chooseSlot(_slot(15));
      expect(p.chooseSlot(_slot(20, available: false)), isFalse);
      p.unknownOutcome = true;
      expect(p.chooseSlot(_slot(20)), isFalse);
      expect(p.selectedSlot, DateTime(2026, 11, 25, 10, 15));
    });

    test('MOB-PICKUP-003 [B] the same slot twice, and again after submitting ends', () {
      final p = _pickup();
      expect(p.chooseSlot(_slot(15)), isTrue);
      expect(p.chooseSlot(_slot(15)), isTrue);
      p.submitting = true;
      expect(p.chooseSlot(_slot(20)), isFalse);
      p.submitting = false;
      expect(p.chooseSlot(_slot(20)), isTrue);
      expect(p.selectedSlot, DateTime(2026, 11, 25, 10, 20));
    });
  });

  group('MD-UT-11 isPayOsCheckoutUrl', () {
    test('MOB-PAY-001 [N] an HTTPS PayOS /web/ address on port 443 is accepted', () {
      expect(isPayOsCheckoutUrl('https://pay.payos.vn/web/abc123'), isTrue);
    });

    test('MOB-PAY-002 [A] other scheme, host, user, fragment, port or path is refused', () {
      for (final url in const [
        'http://pay.payos.vn/web/abc',
        'https://payos.vn/web/abc',
        'https://x.pay.payos.vn/web/abc',
        'https://pay.payos.vn.example.invalid/web/abc',
        'https://u@pay.payos.vn/web/abc',
        'https://pay.payos.vn/web/abc#f',
        'https://pay.payos.vn:444/web/abc',
        'https://pay.payos.vn/pay/abc',
      ]) {
        expect(isPayOsCheckoutUrl(url), isFalse, reason: url);
      }
    });

    test('MOB-PAY-003 [B] empty and bare paths are refused; explicit 443 and encoded paths follow the parser', () {
      expect(isPayOsCheckoutUrl('https://pay.payos.vn'), isFalse);
      expect(isPayOsCheckoutUrl('https://pay.payos.vn/web/'), isFalse);
      expect(isPayOsCheckoutUrl('https://pay.payos.vn/web/a'), isTrue);
      expect(isPayOsCheckoutUrl('https://pay.payos.vn:443/web/a'), isTrue);
      expect(isPayOsCheckoutUrl('https://pay.payos.vn/web/a%20b'), isTrue);
      expect(isPayOsCheckoutUrl('https://pay.payos.vn/web/../admin'), isFalse);
    });
  });

  group('MD-UT-12 toAiMenuItems', () {
    test('MOB-AI-001 [N] an available product keeps its fields and options', () {
      const product = Product(
        id: 'p',
        name: 'Latte',
        category: ProductCategory.coffee,
        categoryName: 'Cà phê',
        price: 35000,
        description: 'Êm',
        icon: '☕',
        available: true,
        sizes: [ProductSize(name: 'L', extraPrice: 6000)],
        allowedToppingIds: [],
        optionGroups: [
          ProductOptionGroup(id: 's', name: 'Đường', minSelect: 0, maxSelect: 1, kind: ProductOptionGroupKind.sugar, options: [Topping(id: 's1', name: '50%', price: 0)]),
          ProductOptionGroup(id: 'i', name: 'Đá', minSelect: 0, maxSelect: 1, kind: ProductOptionGroupKind.ice, options: [Topping(id: 'i1', name: 'Ít đá', price: 0)]),
          ProductOptionGroup(id: 't', name: 'Topping', minSelect: 0, maxSelect: 2, kind: ProductOptionGroupKind.topping, options: [Topping(id: 't1', name: 'Trân châu', price: 8000)]),
        ],
      );
      final item = toAiMenuItems(const [product]).single;
      expect((item.id, item.name, item.price, item.category, item.description), ('p', 'Latte', 35000, 'Cà phê', 'Êm'));
      expect([for (final s in item.sizes) (s.label, s.priceDelta)], [('L', 6000)]);
      expect(item.sugarLevels, ['50%']);
      expect(item.iceLevels, ['Ít đá']);
      expect([for (final t in item.toppings) (t.label, t.priceDelta)], [('Trân châu', 8000)]);
    });

    test('MOB-AI-002 [A] an unavailable product is left out', () {
      const sold = Product(id: 'x', name: 'X', category: ProductCategory.tea, price: 1, description: '', icon: '☕', available: false, sizes: [], allowedToppingIds: []);
      expect([for (final i in toAiMenuItems([sold, _product('a')])) i.id], ['a']);
    });

    test('MOB-AI-003 [B] no products, an empty description and no toppings', () {
      expect(toAiMenuItems(const []), isEmpty);
      final item = toAiMenuItems([_product('a')]).single;
      expect(item.description, isNull);
      expect(item.toppings, isEmpty);
      expect(item.category, 'coffee');
    });
  });

  group('MD-UT-13 local AI suggestions (through groundAiReply)', () {
    test('MOB-AI-004 [N] each food name gets its pairing phrase, unknown food the fallback', () {
      const expected = {
        'Tiramisu': 'Bánh ngọt đậm — hợp cà phê đen / espresso',
        'Croissant': 'Bánh bơ nhẹ — hợp latte / cappuccino',
        'Bánh mì que': 'Mặn nhẹ kiểu Việt — hợp cà phê sữa / bạc xỉu',
        'Hạt điều': 'Snack giòn — hợp trà trái cây / cold brew',
        'Flan': 'Ăn kèm có trên menu chi nhánh này',
      };
      for (final entry in expected.entries) {
        final out = groundAiReply(question: 'Có gì ăn kèm không?', reply: 'ok', suggestions: const [], menu: [_menu(entry.key, category: 'Bánh')]);
        expect(out.suggestions.single.reason, entry.value, reason: entry.key);
      }
    });

    test('MOB-AI-005 [N] asking for a coffee that is not bitter returns the softer ones', () {
      final menu = [_menu('Latte'), _menu('Bạc xỉu'), _menu('Cà phê đen'), _menu('Trà đào')];
      expect(_suggest('Cà phê nào ít đắng?', menu), ['Latte', 'Bạc xỉu']);
    });

    test('MOB-AI-006 [A] a missing intent suggests nothing; black coffee is excluded', () {
      final menu = [_menu('Latte')];
      expect(_suggest('Cà phê nào ngon?', menu), isEmpty);
      expect(_suggest('Món nào ít đắng?', menu), isEmpty);
      expect(_suggest('Cà phê nào ít đắng?', [_menu('Cà phê đen'), _menu('Espresso', description: 'dùng pha latte')]), isEmpty);
    });

    test('MOB-AI-007 [B] zero, three and more matches; accented and unaccented words', () {
      const question = 'Cà phê nào dễ uống?';
      expect(_suggest(question, [_menu('Trà đào')]), isEmpty);
      expect(_suggest(question, [_menu('Latte'), _menu('Cappuccino'), _menu('Cold brew')]), hasLength(3));
      expect(_suggest(question, [_menu('Latte'), _menu('Cappuccino'), _menu('Cold brew'), _menu('Bạc xỉu')]), hasLength(3));
      expect(_suggest('ca phe nào êm dịu?', [_menu('Bac xiu')]), ['Bac xiu']);
      // Current behaviour: the "not bitter" wording is recognised only with accents.
      expect(_suggest('ca phe it dang', [_menu('Latte')]), isEmpty);
    });
  });
}
