import 'dart:convert';

import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/pickup_controller.dart';
import 'package:aicos_mobile/models/customer/pickup_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/main_pickup_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// The pre-order with ordering switched on (AICOS_PICKUP_ORDERING), against a stateful fake of the contract read from the Backend source
// (POST /orders/pickup, POST /payments/transactions, GET /orders/{id}, POST /orders/{id}/cancel). A fake is not evidence about the real
// server: the real run needs an isolated environment (docs/CUSTOMER_PICKUP_IMPLEMENTATION_PROGRESS.md).

const _email = 'khach@aicos.test';
const _password = 'Matkhau-123';

class _Server {
  final orders = <String, Map<String, dynamic>>{};
  final byKey = <String, String>{};
  final payments = <Map<String, dynamic>>[];
  final requests = <http.Request>[];
  var slotFull = false;
  var loseNextAnswer = false;

  /// What the provider answers when the Payment service asks it (POST /payments/transactions/{id}/query).
  var providerPaid = false;
  var queryFails = false;
  var seq = 0;

  Map<String, dynamic> _error(int status, String code) => {
    'errorCode': code,
    'status': status,
  };

  http.Response? handle(http.Request r) {
    final path = r.url.path;
    final tracked =
        path.startsWith('/api/v1/orders/pickup') ||
        path.startsWith('/api/v1/orders/o-') ||
        path.startsWith('/api/v1/payments') ||
        path == '/api/v1/orders/mine';
    if (!tracked) return null;
    requests.add(r);
    http.Response ok(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
    http.Response fail(int status, String code) => http.Response(
      jsonEncode(_error(status, code)),
      status,
      headers: {'content-type': 'application/json'},
    );
    if (path == '/api/v1/orders/mine') return ok(orders.values.toList());
    if (path == '/api/v1/orders/pickup-slots/available') {
      return ok({
        'slotMinutes': 15,
        'cutoffMinutes': 10,
        'capacityPerSlot': 3,
        'slots': <Object>[],
      });
    }
    final body = r.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(r.body) as Map<String, dynamic>;
    if (path == '/api/v1/orders/pickup' && r.method == 'POST') {
      final key = r.headers['Idempotency-Key'];
      if (key != null && byKey.containsKey(key)) {
        return ok(orders[byKey[key]]!);
      }
      if (slotFull) return fail(409, 'pickup.slot_full');
      final id = 'o-${++seq}';
      final qty = (body['items'] as List).fold<int>(
        0,
        (s, i) => s + ((i as Map)['quantity'] as int),
      );
      final order = {
        'id': id,
        'orderCode': 'PT-${1000 + seq}',
        'branchId': body['branchId'],
        'type': 'Takeaway',
        'status': 'Pending',
        'paymentStatus': 'Unpaid',
        'finalAmount': 35000 * qty,
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
        'pickupSlotStartUtc': body['slotStartUtc'],
        'paymentDueAtUtc': DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 15))
            .toIso8601String(),
        'refundStatus': 'None',
        'note': body['note'],
        'items': [
          {
            'productId': (body['items'] as List).first['productId'],
            'productName': 'Latte',
            'unitPrice': 35000,
            'quantity': qty,
            'totalPrice': 35000 * qty,
          },
        ],
      };
      orders[id] = order;
      if (key != null) byKey[key] = id;
      if (loseNextAnswer) {
        loseNextAnswer = false;
        return fail(503, 'service.unavailable');
      }
      return ok(order, 201);
    }
    if (path == '/api/v1/payments/transactions' && r.method == 'POST') {
      final order = orders[body['orderId']];
      if (order == null) return fail(422, 'payment.order_not_found');
      if (order['paymentStatus'] == 'Paid') {
        return fail(409, 'payment.already_paid');
      }
      if (order['status'] == 'Cancelled') {
        return fail(422, 'payment.order_cancelled');
      }
      if (body['amount'] != order['finalAmount']) {
        return fail(422, 'payment.amount_mismatch');
      }
      final payment = {
        'id': 'pay-${payments.length + 1}',
        'orderId': order['id'],
        'amount': order['finalAmount'],
        'method': body['providerCode'],
        'status': 'Pending',
        'checkoutUrl': 'https://pay.example/checkout/${order['id']}',
        'expiresAtUtc': order['paymentDueAtUtc'],
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
      };
      payments.add(payment);
      return ok(payment, 201);
    }
    if (path == '/api/v1/payments/transactions' && r.method == 'GET') {
      final id = r.url.queryParameters['orderId'];
      return ok([
        for (final p in payments.reversed)
          if (p['orderId'] == id) p,
      ]);
    }
    if (path.startsWith('/api/v1/payments/transactions/') &&
        path.endsWith('/query') &&
        r.method == 'POST') {
      if (queryFails) return fail(503, 'payment.provider_unavailable');
      final segments = path.split('/');
      final id = segments[segments.length - 2];
      final payment = payments.where((p) => p['id'] == id).firstOrNull;
      if (payment == null) return fail(404, 'not_found');
      if (providerPaid) pay(payment['orderId'] as String);
      return ok(payment);
    }
    final parts = path.split('/');
    if (path.endsWith('/cancel') && r.method == 'POST') {
      final order = orders[parts[parts.length - 2]];
      if (order == null) return fail(404, 'not_found');
      if (order['paymentStatus'] == 'Paid') return fail(409, 'order.paid');
      order['status'] = 'Cancelled';
      return ok(order);
    }
    final order = orders[parts.last];
    return order == null ? fail(404, 'not_found') : ok(order);
  }

  /// The provider confirms: payment succeeded, the order is paid and confirmed.
  void pay(String orderId) {
    orders[orderId]!['paymentStatus'] = 'Paid';
    orders[orderId]!['status'] = 'Confirmed';
    for (final p in payments.where((p) => p['orderId'] == orderId)) {
      p['status'] = 'Succeeded';
    }
  }
}

class _Rig {
  _Rig({bool ordering = true, String provider = 'Mock'}) {
    final backend = FakeTableBackend();
    final client = MockClient((request) async {
      final answer = server.handle(request);
      if (answer != null) return answer;
      final copy = http.Request(request.method, request.url)
        ..headers.addAll(request.headers)
        ..body = request.body;
      return http.Response.fromStream(await backend.client.send(copy));
    });
    final repository = MainCustomerRepository(
      MainBackendClient(
        baseUrl: Uri.parse('http://gateway.test'),
        client: client,
      ),
      tenantCode: 'aicos-cashier-local',
    );
    hub = CustomerHub(
      repository: repository,
      newKey: () => 'pk-test-${++_n}',
      pickupRepository: MainPickupRepository(
        repository,
        ordering: ordering,
        provider: provider,
      ),
    );
    addTearDown(hub.dispose);
  }
  final server = _Server();
  late final CustomerHub hub;
  var _n = 0;
  PickupController get pickup => hub.pickup!;

  Future<void> readyToSubmit({int quantity = 2}) async {
    await hub.start();
    await hub.context.login(_email, _password);
    await pumpEventQueue();
    await pickup.chooseBranch(pickup.branches.first);
    for (var i = 0; i < quantity; i++) {
      pickup.addItem(CartItemFixture.drink(hub, id: 'p1'));
    }
    pickup.slots = _slots();
    pickup.selectedSlot = pickup.slots!.slots.first.start;
  }

  PickupSlots _slots() {
    final start = DateTime.now().add(const Duration(hours: 2));
    final slot = DateTime(start.year, start.month, start.day, start.hour, 30);
    return PickupSlots(
      branchId: pickup.branch!.id,
      day: DateTime(slot.year, slot.month, slot.day),
      slotMinutes: 15,
      cutoffMinutes: 10,
      slots: [
        PickupSlot(
          start: slot,
          end: slot.add(const Duration(minutes: 15)),
          capacity: 3,
          booked: 0,
          locked: false,
          available: true,
        ),
      ],
    );
  }
}

void main() {
  test(
    'ordering is a capability of the adapter, off unless switched on',
    () async {
      final off = _Rig(ordering: false);
      expect(off.pickup.capabilities.create, isFalse);
      final on = _Rig();
      expect(on.pickup.capabilities.create, isTrue);
      expect(on.pickup.capabilities.pay, isTrue);
    },
  );

  test(
    'placing an order sends the key, the slot in UTC and the lines without any price',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      expect(await rig.pickup.submit(), PickupSubmitResult.placed);
      final request = rig.server.requests.firstWhere(
        (r) => r.url.path == '/api/v1/orders/pickup',
      );
      expect(request.headers['Idempotency-Key'], 'pk-test-1');
      expect(request.headers['Authorization'], startsWith('Bearer '));
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['slotStartUtc'], endsWith('Z'));
      final item = (body['items'] as List).single as Map<String, dynamic>;
      expect(item['quantity'], 2);
      expect(item.keys, isNot(contains('unitPrice')));
      expect(body.keys, isNot(contains('amount')));
      final order = rig.pickup.placed!;
      expect(order.total, 70000, reason: 'the total is the server\'s');
      expect(order.stage, PickupStage.awaitingPayment);
    },
  );

  test(
    'a lost answer: the same request is sent again with the same key and one order exists',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      rig.server.loseNextAnswer = true;
      expect(await rig.pickup.submit(), PickupSubmitResult.unknown);
      expect(rig.pickup.cartEditable, isFalse);
      expect(await rig.pickup.recoverSubmit(), isTrue);
      expect(
        rig.pickup.cartCount,
        2,
        reason: 'the cart is still there to send again',
      );
      expect(await rig.pickup.submit(), PickupSubmitResult.placed);
      expect(rig.server.orders, hasLength(1));
      final keys = rig.server.requests
          .where((r) => r.url.path == '/api/v1/orders/pickup')
          .map((r) => r.headers['Idempotency-Key'])
          .toSet();
      expect(keys, {'pk-test-1'}, reason: 'both sends used one key');
    },
  );

  test(
    'a slot that filled up meanwhile: told in Vietnamese, slots read again, cart kept',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      rig.server.slotFull = true;
      expect(await rig.pickup.submit(), PickupSubmitResult.slotGone);
      expect(rig.pickup.submitError, contains('đầy'));
      expect(rig.pickup.selectedSlot, isNull);
      expect(rig.pickup.cartCount, 2);
      expect(rig.server.orders, isEmpty);
    },
  );

  test(
    'paying sends the order\'s own total from the server and shows the checkout; the order is paid only after the server says so',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      await rig.pickup.submit();
      final id = rig.pickup.placed!.id;
      final attempt = await rig.pickup.startPayment(id);
      expect(attempt!.state, PickupAttemptState.pending);
      expect(attempt.qrContent, 'https://pay.example/checkout/$id');
      expect(
        attempt.testOnly,
        isTrue,
        reason: 'the Mock provider is test only',
      );
      final request = rig.server.requests.lastWhere(
        (r) =>
            r.url.path == '/api/v1/payments/transactions' && r.method == 'POST',
      );
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['amount'], 70000);
      expect(body['orderId'], id);
      expect(body['providerCode'], 'Mock');
      await rig.pickup.checkPayment(id);
      expect(rig.pickup.orderById(id)!.payment, PickupPayment.unpaid);
      rig.server.pay(id);
      await rig.pickup.checkPayment(id);
      expect(rig.pickup.orderById(id)!.payment, PickupPayment.paid);
      expect(rig.pickup.orderById(id)!.stage, PickupStage.confirmed);
      expect(rig.pickup.attempts[id]!.state, PickupAttemptState.confirmed);
    },
  );

  test(
    'paying an order that is not yours or does not exist fails and marks nothing paid',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      expect(await rig.pickup.startPayment('o-999'), isNull);
      expect(rig.pickup.payError, isNotNull);
      expect(rig.server.payments, isEmpty);
    },
  );

  test(
    'paying an already paid or cancelled order is refused with a clear message',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      await rig.pickup.submit();
      final id = rig.pickup.placed!.id;
      expect(await rig.pickup.cancelOrder(id), isTrue);
      expect(await rig.pickup.startPayment(id), isNull);
      expect(rig.pickup.payError, contains('không thể thanh toán'));
    },
  );

  test(
    'cancelling an unpaid order works, a paid one is refused by the server and stays',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      await rig.pickup.submit();
      final id = rig.pickup.placed!.id;
      await rig.pickup.startPayment(id);
      rig.server.pay(id);
      expect(await rig.pickup.cancelOrder(id), isFalse);
      await rig.pickup.checkPayment(id);
      expect(rig.pickup.orderById(id)!.payment, PickupPayment.paid);
    },
  );

  test(
    'only member routes are used: no Staff or Cashier endpoint, no simulate',
    () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      await rig.pickup.submit();
      await rig.pickup.startPayment(rig.pickup.placed!.id);
      for (final r in rig.server.requests) {
        expect(r.url.path, isNot(contains('/simulate')));
        expect(r.url.path, isNot(contains('/staff')));
        expect(r.url.path, isNot(contains('/deliver')));
        expect(r.url.path, isNot(contains('/cash')));
        expect(r.headers['Authorization'], startsWith('Bearer '));
      }
    },
  );
  group('checking a payOS payment', () {
    Future<(_Rig, String)> pending() async {
      final rig = _Rig(provider: 'PayOS');
      await rig.readyToSubmit();
      await rig.pickup.submit();
      final id = rig.pickup.placed!.id;
      await rig.pickup.startPayment(id);
      return (rig, id);
    }

    List<String> queries(_Rig rig) => [
      for (final r in rig.server.requests)
        if (r.method == 'POST' && r.url.path.endsWith('/query')) r.url.path,
    ];

    test(
      'asks the provider through the Payment service and shows the order paid once the transfer arrived',
      () async {
        final (rig, id) = await pending();
        expect(rig.pickup.attempts[id]!.paymentId, 'pay-1');
        rig.server.providerPaid = true;
        await rig.pickup.checkPayment(id);
        expect(queries(rig), ['/api/v1/payments/transactions/pay-1/query']);
        expect(rig.pickup.attempts[id]!.state, PickupAttemptState.confirmed);
        expect(rig.pickup.orderById(id)!.payment, PickupPayment.paid);
      },
    );

    test(
      'while the provider has not seen the transfer the order stays unpaid',
      () async {
        final (rig, id) = await pending();
        await rig.pickup.checkPayment(id);
        expect(queries(rig), hasLength(1));
        expect(rig.pickup.attempts[id]!.state, PickupAttemptState.pending);
        expect(rig.pickup.orderById(id)!.payment, PickupPayment.unpaid);
      },
    );

    test('a failing query loses nothing and shows no error', () async {
      final (rig, id) = await pending();
      rig.server.queryFails = true;
      await rig.pickup.checkPayment(id);
      expect(queries(rig), hasLength(1));
      expect(rig.pickup.attempts[id]!.state, PickupAttemptState.pending);
      expect(rig.pickup.payError, isNull);
    });

    test('a settled attempt is not asked again', () async {
      final (rig, id) = await pending();
      rig.server.providerPaid = true;
      await rig.pickup.checkPayment(id);
      await rig.pickup.checkPayment(id);
      expect(queries(rig), hasLength(1));
    });

    test('the Mock (test-only) provider is never asked', () async {
      final rig = _Rig();
      await rig.readyToSubmit();
      await rig.pickup.submit();
      final id = rig.pickup.placed!.id;
      await rig.pickup.startPayment(id);
      await rig.pickup.checkPayment(id);
      expect(queries(rig), isEmpty);
    });
  });
}
