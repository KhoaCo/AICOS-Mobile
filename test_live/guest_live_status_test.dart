// Live check of R4 against a real gateway and the real SignalR hub (/hubs/orders). NOT part of `flutter test`: it only runs when it is given an
// address, and it must only ever be given an ISOLATED test stack (it scans a table, orders, and a barista account moves the ticket).
//
//   flutter test test_live/guest_live_status_test.dart ^
//     --dart-define=GE_BASE=http://127.0.0.1:18090 --dart-define=GE_TENANT=<tenant code> --dart-define=GE_QR=<QR token of a FRESH table> ^
//     --dart-define=GE_BARISTA=<barista login> --dart-define=GE_BARISTA_PW=<its password>
//
// The "phone" is the real app code (repository, controllers, SignalR channel). The barista moves the kitchen ticket through REST only; the test
// never calls refresh on the phone, so the status can only change if the live channel (or the fallback) does it.
import 'dart:convert';

import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/customer/guest_live_channel.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _base = String.fromEnvironment('GE_BASE');
const _tenant = String.fromEnvironment('GE_TENANT');
const _qr = String.fromEnvironment('GE_QR');
const _barista = String.fromEnvironment('GE_BARISTA');
const _baristaPw = String.fromEnvironment('GE_BARISTA_PW');

Future<void> _until(
  bool Function() ready,
  String what, {
  Duration within = const Duration(seconds: 8),
}) async {
  final end = DateTime.now().add(within);
  while (!ready() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  expect(ready(), isTrue, reason: 'timed out waiting for $what');
}

Future<Map<String, dynamic>> _staff(
  String method,
  String path, {
  String? token,
  Map<String, dynamic>? body,
  Map<String, String> headers = const {},
}) async {
  final request = http.Request(method, Uri.parse('$_base$path'))
    ..headers.addAll({
      if (token != null) 'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
      ...headers,
    });
  if (body != null) request.body = jsonEncode(body);
  final response = await http.Response.fromStream(await request.send());
  final decoded = response.body.isEmpty ? null : jsonDecode(response.body);
  if (response.statusCode >= 300) {
    fail('$method $path -> ${response.statusCode}');
  }
  return {'data': decoded};
}

void main() {
  final skip =
      (_base.isEmpty || _tenant.isEmpty || _qr.isEmpty || _barista.isEmpty)
      ? 'give GE_BASE, GE_TENANT, GE_QR, GE_BARISTA and GE_BARISTA_PW (an isolated stack only)'
      : null;

  test(
    'real hub: the kitchen moves the ticket and the guest screen follows by itself',
    skip: skip,
    () => _scenario(brokenHub: false),
    timeout: const Timeout(Duration(minutes: 2)),
  );
  test(
    'hub unreachable: the real SignalR client fails, the guest falls back to polling and still follows the kitchen',
    skip: skip,
    () => _scenario(brokenHub: true),
    timeout: const Timeout(Duration(minutes: 2)),
  );
  test(
    'whole table life: paid and then closed by the cashier, the guest app follows without a refresh',
    skip: skip,
    _closeScenario,
    timeout: const Timeout(Duration(minutes: 4)),
  );
}

Future<void> _scenario({required bool brokenHub}) async {
  {
    {
      var n = 0;
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final phone = CustomerHub(
        repository: MainCustomerRepository(
          MainBackendClient(baseUrl: Uri.parse(_base), client: http.Client()),
          tenantCode: _tenant,
          // The broken hub is a real SignalR client pointed at a port nobody listens on; REST still goes to the real gateway.
          liveChannel: brokenHub
              ? (url, handlers) => SignalRGuestLiveChannel(
                  Uri.parse('http://127.0.0.1:1/hubs/orders?sessionToken=x'),
                  handlers,
                )
              : null,
          liveTiming: brokenHub
              ? const LiveTiming(poll: Duration(seconds: 2))
              : const LiveTiming(),
        ),
        newKey: () => 'live-r4-$stamp-${++n}',
      );
      addTearDown(phone.dispose);
      await phone.start();
      await _until(() => phone.catalog.products.isNotEmpty, 'the real menu');
      final product = phone.catalog.products.first;

      expect(await phone.context.scan(_qr), isA<ScanAccepted>());
      expect(
        await phone.orders.addItem(
          CartItem(
            id: '',
            product: product,
            size: product.sizes.isNotEmpty
                ? product.sizes.first
                : const ProductSize(name: '', extraPrice: 0),
            quantity: 1,
            toppings: const [],
          ),
        ),
        AddResult.added,
      );
      final order = await phone.orders.submit();
      expect(order, isNotNull, reason: phone.orders.submitError);
      GuestOrderStatus status() => phone.orders.orderById(order!.id)!.status;
      expect(status(), GuestOrderStatus.received);

      // The real SignalR channel comes up by itself (or, with a broken hub, the guest ends up polling).
      final expected = brokenHub ? LiveStatus.polling : LiveStatus.live;
      await _until(
        () => phone.live.value == expected,
        'the live status ${expected.name} (status is ${phone.live.value})',
        within: const Duration(seconds: 15),
      );

      final login = await _staff(
        'POST',
        '/api/v1/identity/auth/login',
        body: {'login': _barista, 'password': _baristaPw},
      );
      final token = (login['data'] as Map)['accessToken'] as String;

      Future<Map<String, dynamic>> ticket() async {
        for (var i = 0; i < 40; i++) {
          final queue =
              (await _staff(
                    'GET',
                    '/api/v1/kitchen/queue',
                    token: token,
                  ))['data']
                  as List;
          for (final t in queue) {
            if ((t as Map)['orderId'] == order!.id) {
              return t.cast<String, dynamic>();
            }
          }
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
        fail('the order never reached the Bar queue');
      }

      final t = await ticket();
      final clock = Stopwatch()..start();
      await _staff(
        'POST',
        '/api/v1/kitchen/barista/tickets/${t['id']}/accept',
        token: token,
        headers: {'Idempotency-Key': 'r4-accept-$stamp'},
        body: {'expectedStatus': 'Pending', 'expectedRemakeCount': 0},
      );
      // No refresh is called on the phone from here on.
      await _until(
        () => status() == GuestOrderStatus.preparing,
        'the guest to see "Đang pha chế"',
        within: brokenHub
            ? const Duration(seconds: 12)
            : const Duration(seconds: 6),
      );
      final firstMs = clock.elapsedMilliseconds;
      // ignore: avoid_print
      print(
        'R4 live (${brokenHub ? 'polling' : 'hub'}): accept -> guest saw "${status().label}" after $firstMs ms; channel ${phone.live.value.name}',
      );
      expect(phone.live.value, expected);
      if (!brokenHub) {
        expect(
          firstMs,
          lessThan(6000),
          reason: 'faster than the 10 s fallback poll, so the hub did it',
        );
      }

      clock
        ..reset()
        ..start();
      await _staff(
        'PUT',
        '/api/v1/kitchen/tickets/${t['id']}/status',
        token: token,
        body: {
          'status': 'ReadyForPickup',
          'expectedStatus': 'Brewing',
          'expectedRemakeCount': 0,
        },
      );
      await _until(
        () => status() == GuestOrderStatus.ready,
        'the guest to see "Đã pha xong"',
        within: brokenHub
            ? const Duration(seconds: 12)
            : const Duration(seconds: 6),
      );
      // ignore: avoid_print
      print(
        'R4 live: ready -> guest saw "${status().label}" after ${clock.elapsedMilliseconds} ms',
      );
    }
  }
}

const _cashier = String.fromEnvironment('GE_CASHIER');
const _cashierPw = String.fromEnvironment('GE_CASHIER_PW');

/// The whole table life on a real hub: order -> kitchen -> delivered -> the cashier collects cash for the session bill -> the cashier closes the
/// session. The guest app only listens: it must see the bill paid and then the session closed without any refresh call.
Future<void> _closeScenario() async {
  var n = 0;
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final phone = CustomerHub(
    repository: MainCustomerRepository(
      MainBackendClient(baseUrl: Uri.parse(_base), client: http.Client()),
      tenantCode: _tenant,
    ),
    newKey: () => 'live-close-$stamp-${++n}',
  );
  addTearDown(phone.dispose);
  await phone.start();
  await _until(() => phone.catalog.products.isNotEmpty, 'the real menu');
  final product = phone.catalog.products.first;
  expect(await phone.context.scan(_qr), isA<ScanAccepted>());
  expect(
    await phone.orders.addItem(
      CartItem(
        id: '',
        product: product,
        size: product.sizes.isNotEmpty
            ? product.sizes.first
            : const ProductSize(name: '', extraPrice: 0),
        quantity: 1,
        toppings: const [],
      ),
    ),
    AddResult.added,
  );
  final order = await phone.orders.submit();
  expect(order, isNotNull, reason: phone.orders.submitError);
  final sessionId = phone.context.session!.id;
  await _until(
    () => phone.live.value == LiveStatus.live,
    'the live channel',
    within: const Duration(seconds: 15),
  );

  Future<String> login(String who, String pw) async =>
      ((await _staff(
                'POST',
                '/api/v1/identity/auth/login',
                body: {'login': who, 'password': pw},
              ))['data']
              as Map)['accessToken']
          as String;
  final baristaToken = await login(_barista, _baristaPw);
  final cashierToken = await login(_cashier, _cashierPw);

  final queue =
      (await _staff(
            'GET',
            '/api/v1/kitchen/queue',
            token: baristaToken,
          ))['data']
          as List;
  final ticket =
      queue.cast<Map>().firstWhere((t) => t['orderId'] == order!.id)
          as Map<String, dynamic>;
  await _staff(
    'POST',
    '/api/v1/kitchen/barista/tickets/${ticket['id']}/accept',
    token: baristaToken,
    headers: {'Idempotency-Key': 'close-accept-$stamp'},
    body: {'expectedStatus': 'Pending', 'expectedRemakeCount': 0},
  );
  await _staff(
    'PUT',
    '/api/v1/kitchen/tickets/${ticket['id']}/status',
    token: baristaToken,
    body: {
      'status': 'ReadyForPickup',
      'expectedStatus': 'Brewing',
      'expectedRemakeCount': 0,
    },
  );
  await _staff(
    'POST',
    '/api/v1/orders/${order!.id}/deliver',
    token: cashierToken,
    body: {},
  );
  await _until(
    () => phone.orders.orderById(order.id)!.status == GuestOrderStatus.served,
    'the guest to see "Đã phục vụ"',
    within: const Duration(seconds: 8),
  );

  // The cashier collects cash for the whole session bill.
  final bill =
      (await _staff(
            'GET',
            '/api/v1/payments/bills?sessionId=$sessionId',
            token: cashierToken,
          ))['data']
          as Map<String, dynamic>;
  final quote = bill['quote'] as Map;
  final total =
      (quote['total'] ?? quote['finalAmount'] ?? quote['amountDue']) as num;
  final clock = Stopwatch()..start();
  await _staff(
    'POST',
    '/api/v1/payments/bills/${bill['id']}/payments/cash',
    token: cashierToken,
    headers: {'Idempotency-Key': 'close-cash-$stamp'},
    body: {
      'sessionId': bill['sessionId'],
      'fingerprint': bill['fingerprint'],
      'amountTendered': total.toInt(),
      'confirmReceived': true,
    },
  );
  await _until(
    () =>
        phone.orders.bill?.paid == true ||
        phone.context.session?.status != TableSessionStatus.open,
    'the guest app to see the bill paid',
    within: const Duration(seconds: 75),
  );
  // ignore: avoid_print
  print(
    'R4 live: cash collected -> guest app saw paid=${phone.orders.bill?.paid}, session=${phone.context.session?.status.name} after ${clock.elapsedMilliseconds} ms',
  );

  // The cashier closes the table session.
  final sid = '/api/v1/orders/qr/sessions/$sessionId';
  final eligibility =
      (await _staff(
            'GET',
            '$sid/close-eligibility',
            token: cashierToken,
          ))['data']
          as Map;
  expect(eligibility['canClose'], isTrue, reason: '$eligibility');
  clock
    ..reset()
    ..start();
  await _staff('POST', '$sid/close', token: cashierToken, body: {});
  await _until(
    () => phone.context.session?.status == TableSessionStatus.closed,
    'the guest app to see the session closed',
    within: const Duration(seconds: 75),
  );
  // ignore: avoid_print
  print(
    'R4 live: session closed -> guest app saw "${phone.context.session?.status.name}" after ${clock.elapsedMilliseconds} ms',
  );
  expect(phone.context.canOrder, isFalse);
}
