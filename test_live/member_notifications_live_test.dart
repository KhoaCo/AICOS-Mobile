// Live check of R6 (notifications) against a real gateway: real Identity, Ordering (hub), Customer service and staff services. NOT part of
// `flutter test`: it only runs when it is given an address, and it must only ever be given an ISOLATED test stack.
//
//   flutter test test_live/member_notifications_live_test.dart ^
//     --dart-define=GE_BASE=http://127.0.0.1:18090 --dart-define=GE_TENANT=<tenant code> ^
//     --dart-define=GE_QR=<QR token of a FRESH table> --dart-define=GE_QR2=<QR token of a SECOND FRESH table> ^
//     --dart-define=GE_BARISTA=... --dart-define=GE_BARISTA_PW=... --dart-define=GE_CASHIER=... --dart-define=GE_CASHIER_PW=...
//
// The member account is created by the test with a random password that is never printed. The phone sees staff actions only through the app's
// own channel (hub hint -> REST), never through a refresh call.
import 'dart:convert';
import 'dart:math';

import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _base = String.fromEnvironment('GE_BASE');
const _tenant = String.fromEnvironment('GE_TENANT');
const _qr = String.fromEnvironment('GE_QR');
const _qr2 = String.fromEnvironment('GE_QR2');
const _barista = String.fromEnvironment('GE_BARISTA');
const _baristaPw = String.fromEnvironment('GE_BARISTA_PW');
const _cashier = String.fromEnvironment('GE_CASHIER');
const _cashierPw = String.fromEnvironment('GE_CASHIER_PW');

Future<Map<String, dynamic>> _call(
  String method,
  String path, {
  String? token,
  Map<String, dynamic>? body,
  Map<String, String> headers = const {},
  int expect = 200,
}) async {
  final request = http.Request(method, Uri.parse('$_base$path'))
    ..headers.addAll({
      if (token != null) 'Authorization': 'Bearer $token',
      if (body != null) 'Content-Type': 'application/json',
      ...headers,
    });
  if (body != null) request.body = jsonEncode(body);
  final response = await http.Response.fromStream(await request.send());
  if (response.statusCode != expect &&
      !(expect == 200 && response.statusCode == 201)) {
    fail('$method $path -> ${response.statusCode}');
  }
  if (response.body.isEmpty) return {};
  final decoded = jsonDecode(response.body);
  return decoded is Map<String, dynamic> ? decoded : {'list': decoded};
}

Future<void> _until(
  bool Function() ready,
  String what, {
  int seconds = 10,
}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (!ready() && DateTime.now().isBefore(end)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ready(), isTrue, reason: 'timed out waiting for $what');
}

CustomerHub _phone(int stamp) {
  var n = 0;
  return CustomerHub(
    repository: MainCustomerRepository(
      MainBackendClient(baseUrl: Uri.parse(_base), client: http.Client()),
      tenantCode: _tenant,
    ),
    newKey: () => 'live-r6-$stamp-${++n}',
  );
}

Future<GuestOrder> _order(CustomerHub phone) async {
  await _until(() => phone.catalog.products.isNotEmpty, 'the real menu');
  final product = phone.catalog.products.first;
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
  return order!;
}

Future<String> _login(String who, String pw) async =>
    (await _call(
          'POST',
          '/api/v1/identity/auth/login',
          body: {'login': who, 'password': pw},
        ))['accessToken']
        as String;

Future<Map<String, dynamic>> _ticket(String barista, String orderId) async {
  for (var i = 0; i < 40; i++) {
    final queue =
        (await _call('GET', '/api/v1/kitchen/queue', token: barista))['list']
            as List;
    for (final t in queue) {
      if ((t as Map)['orderId'] == orderId) return t.cast<String, dynamic>();
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  fail('the order never reached the Bar queue');
}

void main() {
  final skip =
      (_base.isEmpty ||
          _qr.isEmpty ||
          _qr2.isEmpty ||
          _barista.isEmpty ||
          _cashier.isEmpty)
      ? 'give GE_BASE, GE_TENANT, GE_QR, GE_QR2 and the staff logins (an isolated stack only)'
      : null;

  test(
    'real stack: a guest is told on the phone, a member reads the inbox of the server',
    skip: skip,
    () async {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final barista = await _login(_barista, _baristaPw);
      final cashier = await _login(_cashier, _cashierPw);

      // ---- a guest: no account, no inbox on the server; the phone makes the notifications from what it sees -----------------------------------
      final guest = _phone(stamp);
      addTearDown(guest.dispose);
      await guest.start();
      expect(await guest.context.scan(_qr2), isA<ScanAccepted>());
      final guestOrder = await _order(guest);
      await _until(
        () => guest.notifications.items.any((n) => n.title == 'Đã nhận đơn'),
        'the guest "received" notification',
      );
      final guestTicket = await _ticket(barista, guestOrder.id);
      await _call(
        'POST',
        '/api/v1/kitchen/barista/tickets/${guestTicket['id']}/accept',
        token: barista,
        headers: {'Idempotency-Key': 'r6-guest-$stamp'},
        body: {'expectedStatus': 'Pending', 'expectedRemakeCount': 0},
      );
      await _until(
        () => guest.notifications.items.any((n) => n.title == 'Đang pha chế'),
        'the guest "preparing" notification (hub hint -> REST -> phone)',
      );
      final guestTitles = guest.notifications.items
          .map((n) => n.title)
          .toList();
      // ignore: avoid_print
      print(
        'R6 live (guest): $guestTitles, unread=${guest.notifications.unreadCount}',
      );
      expect(guest.notifications.unreadCount, greaterThanOrEqualTo(2));
      await guest.notifications.markAllRead();
      expect(guest.notifications.unreadCount, 0);

      // ---- a member: the inbox is the server's ---------------------------------------------------------------------------------------------
      final random = Random.secure();
      final email = 'r6-$stamp@ge.invalid';
      final password =
          'Pw-${List.generate(12, (_) => random.nextInt(36).toRadixString(36)).join()}-9Z';
      await _call(
        'POST',
        '/api/v1/identity/auth/register',
        body: {
          'fullName': 'Khách Thử R6',
          'email': email,
          'password': password,
          'confirmPassword': password,
        },
        expect: 201,
      );
      final member = _phone(stamp + 1);
      addTearDown(member.dispose);
      await member.start();
      await member.context.login(email, password);
      expect(await member.context.scan(_qr), isA<ScanAccepted>());
      final order = await _order(member);

      final ticket = await _ticket(barista, order.id);
      await _call(
        'POST',
        '/api/v1/kitchen/barista/tickets/${ticket['id']}/accept',
        token: barista,
        headers: {'Idempotency-Key': 'r6-member-$stamp'},
        body: {'expectedStatus': 'Pending', 'expectedRemakeCount': 0},
      );
      // The Backend writes no notification for "preparing": the inbox is still empty after the barista accepts.
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(member.notifications.items, isEmpty);
      await _call(
        'PUT',
        '/api/v1/kitchen/tickets/${ticket['id']}/status',
        token: barista,
        body: {
          'status': 'ReadyForPickup',
          'expectedStatus': 'Brewing',
          'expectedRemakeCount': 0,
        },
      );
      await _until(
        () =>
            member.notifications.items.any((n) => n.title.contains('sẵn sàng')),
        'the "ready" notification of the server (hub hint -> inbox, without a refresh call)',
        seconds: 15,
      );
      await _call(
        'POST',
        '/api/v1/orders/${order.id}/deliver',
        token: cashier,
        body: {},
      );
      final bill = await _call(
        'GET',
        '/api/v1/payments/bills?sessionId=${member.context.session!.id}',
        token: cashier,
      );
      final quote = bill['quote'] as Map;
      await _call(
        'POST',
        '/api/v1/payments/bills/${bill['id']}/payments/cash',
        token: cashier,
        headers: {'Idempotency-Key': 'r6-cash-$stamp'},
        body: {
          'sessionId': bill['sessionId'],
          'fingerprint': bill['fingerprint'],
          'amountTendered':
              ((quote['total'] ?? quote['finalAmount'] ?? quote['amountDue'])
                      as num)
                  .toInt(),
          'confirmReceived': true,
        },
      );
      await _until(
        () => member.notifications.items.length >= 3,
        'ready, paid and completed in the inbox',
        seconds: 25,
      );
      final titles = member.notifications.items
          .map((n) => '${n.title}${n.isRead ? " (đọc)" : ""}')
          .toList();
      // ignore: avoid_print
      print(
        'R6 live (member): $titles, unread=${member.notifications.unreadCount}',
      );
      expect(
        member.notifications.items.every(
          (n) => n.customerId == member.context.identity!.id,
        ),
        isTrue,
      );

      // Read one: the server remembers it; then read all.
      final unreadBefore = member.notifications.unreadCount;
      await member.notifications.markRead(member.notifications.items.first.id);
      expect(member.notifications.unreadCount, unreadBefore - 1);
      await member.notifications.refresh();
      expect(
        member.notifications.unreadCount,
        unreadBefore - 1,
        reason: 'the server kept it read',
      );
      await member.notifications.markAllRead();
      await member.notifications.refresh();
      expect(
        member.notifications.unreadCount,
        0,
        reason: 'the server agrees: everything is read',
      );
      expect(member.notifications.actionError, isNull);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
