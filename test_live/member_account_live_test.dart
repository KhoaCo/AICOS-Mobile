// Live check of R5 (member account) against a real gateway: real Identity, real Customer service, real Ordering. NOT part of `flutter test`:
// it only runs when it is given an address, and it must only ever be given an ISOLATED test stack (it registers an account and orders).
//
//   flutter test test_live/member_account_live_test.dart ^
//     --dart-define=GE_BASE=http://127.0.0.1:18090 --dart-define=GE_TENANT=<tenant code> --dart-define=GE_QR=<QR token of a FRESH table>
//
// The account is created by the test itself with a random password that is never printed.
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

Future<Map<String, dynamic>> _post(
  String path,
  Map<String, dynamic> body, {
  String? token,
  int expect = 200,
}) async {
  final response = await http.post(
    Uri.parse('$_base$path'),
    headers: {
      'Content-Type': 'application/json',
      'Authorization': ?(token == null ? null : 'Bearer $token'),
    },
    body: jsonEncode(body),
  );
  if (response.statusCode != expect) {
    fail('POST $path -> ${response.statusCode}');
  }
  return response.body.isEmpty
      ? {}
      : jsonDecode(response.body) as Map<String, dynamic>;
}

Future<void> _until(bool Function() ready, String what) async {
  for (var i = 0; i < 80 && !ready(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  expect(ready(), isTrue, reason: 'timed out waiting for $what');
}

void main() {
  final skip = (_base.isEmpty || _tenant.isEmpty || _qr.isEmpty)
      ? 'give GE_BASE, GE_TENANT and GE_QR (an isolated stack only)'
      : null;

  test(
    'real stack: register, sign in, profile, order as a member, my orders, edit profile, sign out',
    skip: skip,
    () async {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final email = 'r5-$stamp@ge.invalid';
      final random = Random.secure();
      final password =
          'Pw-${List.generate(12, (_) => random.nextInt(36).toRadixString(36)).join()}-9Z';
      await _post('/api/v1/identity/auth/register', {
        'fullName': 'Khách Thử R5',
        'email': email,
        'password': password,
        'confirmPassword': password,
      }, expect: 201);

      var n = 0;
      final phone = CustomerHub(
        repository: MainCustomerRepository(
          MainBackendClient(baseUrl: Uri.parse(_base), client: http.Client()),
          tenantCode: _tenant,
        ),
        newKey: () => 'live-r5-$stamp-${++n}',
      );
      addTearDown(phone.dispose);
      await phone.start();
      expect(phone.repository.capabilities.login, isTrue);

      // A wrong password is refused with the Vietnamese message and signs nobody in.
      await expectLater(
        phone.context.login(email, 'sai-mat-khau-1'),
        throwsA(
          isA<CustomerApiException>().having(
            (e) => e.message,
            'message',
            'Email hoặc mật khẩu chưa đúng.',
          ),
        ),
      );
      expect(phone.context.identity, isNull);

      // Sign in: login + select-brand + profile.
      await phone.context.login(email, password);
      final me = phone.context.identity!;
      expect(me.email, email);
      expect(me.displayName, 'Khách Thử R5');
      // The customer profile is created by an event after select-brand; the app must show a sensible state either way.
      // ignore: avoid_print
      print(
        'R5 live: signed in; detailsKnown=${me.detailsKnown} tier="${me.tier}" points=${me.points}',
      );
      // The app reads tier and points again until they arrive (the screen does it on a timer): the same call must get them from the real
      // customer service within a few seconds, as a brand-new Member with no points.
      for (var i = 0; i < 20 && !phone.context.identity!.detailsKnown; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        await phone.context.refreshIdentity();
      }
      final known = phone.context.identity!;
      expect(
        known.detailsKnown,
        isTrue,
        reason: 'the loyalty profile never arrived',
      );
      expect(known.tier, 'Thành viên');
      expect(known.points, 0);
      // ignore: avoid_print
      print(
        'R5 live: loyalty profile arrived: tier="${known.tier}" points=${known.points}',
      );

      // Seat at the table and order as a member: the order must be linked to the account.
      expect(await phone.context.scan(_qr), isA<ScanAccepted>());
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

      // "My orders" shows it (only possible if the order carries the member).
      await phone.account.load();
      expect(
        phone.account.status,
        LoadStatus.ready,
        reason: phone.account.error,
      );
      final mine = phone.account.history.where((o) => o.code == order!.code);
      expect(
        mine,
        hasLength(1),
        reason: 'the member order is in "Đơn của tôi"',
      );
      expect(mine.single.branchName, isNot('Chưa cập nhật'));
      // ignore: avoid_print
      print(
        'R5 live: order ${order!.code} listed for the member; history=${phone.account.history.length} vouchers=${phone.account.vouchers.length}',
      );

      // The profile can be edited and reads back.
      await phone.context.updateProfile(
        name: 'Khách Thử R5 (đã sửa)',
        phone: '0987654321',
        birthday: DateTime(1999, 5, 6),
      );
      final edited = phone.context.identity!;
      expect(edited.displayName, 'Khách Thử R5 (đã sửa)');
      expect(edited.phone, '0987654321');
      expect(edited.birthday, DateTime(1999, 5, 6));

      // Sign out drops personal data, keeps the table and the cart, and the server session really ends.
      final tableId = phone.context.session!.id;
      phone.context.logout();
      expect(phone.context.identity, isNull);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(phone.account.history, isEmpty);
      expect(phone.context.session?.id, tableId);

      // The same account can sign in again (the password still works) and sees its order: nothing was lost by signing out.
      await phone.context.login(email, password);
      await phone.account.load();
      expect(
        phone.account.history.where((o) => o.code == order.code),
        hasLength(1),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'real stack contract: refresh rotates tokens and a logged-out refresh token is refused',
    skip: skip,
    () async {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final email = 'r5c-$stamp@ge.invalid';
      final random = Random.secure();
      final password =
          'Pw-${List.generate(12, (_) => random.nextInt(36).toRadixString(36)).join()}-9Z';
      await _post('/api/v1/identity/auth/register', {
        'fullName': 'Khách Hợp Đồng',
        'email': email,
        'password': password,
        'confirmPassword': password,
      }, expect: 201);
      final first = await _post('/api/v1/identity/auth/login', {
        'login': email,
        'password': password,
      });
      final branded = await _post('/api/v1/identity/auth/select-brand', {
        'refreshToken': first['refreshToken'],
        'tenantCode': _tenant,
      }, token: first['accessToken'] as String);
      expect(branded['activeBrandCode'], _tenant);
      final refreshed = await _post('/api/v1/identity/auth/refresh', {
        'refreshToken': branded['refreshToken'],
      });
      expect(refreshed['refreshToken'], isNot(branded['refreshToken']));
      expect(
        refreshed['activeBrandCode'],
        _tenant,
        reason: 'the brand choice survives a refresh',
      );
      // The rotated token is single use: the old one is refused.
      await _post('/api/v1/identity/auth/refresh', {
        'refreshToken': branded['refreshToken'],
      }, expect: 401);
      await _post('/api/v1/identity/auth/logout', {
        'refreshToken': refreshed['refreshToken'],
      }, expect: 204);
      await _post('/api/v1/identity/auth/refresh', {
        'refreshToken': refreshed['refreshToken'],
      }, expect: 401);
    },
    timeout: const Timeout(Duration(minutes: 1)),
  );
}
