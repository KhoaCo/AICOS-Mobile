import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'main_customer_fixtures.dart';
import 'table_ordering_fixtures.dart';

// R5: the member account against a fake of the real Backend contract (identity, customer service, "my orders"). Nothing here is evidence
// about the real server; the live run on the isolated stack is.

const _email = 'khach@aicos.test';
const _password = 'Matkhau-123';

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

Future<(FakeTableBackend, CustomerHub)> _hub({bool seat = false}) async {
  final backend = FakeTableBackend();
  var n = 0;
  final hub = CustomerHub(
    repository: backend.repository(),
    newKey: () => 'op-member-${++n}',
  );
  addTearDown(hub.dispose);
  await hub.start();
  if (seat) {
    expect(
      await hub.context.scan('https://shop.example/q/$tableToken'),
      isA<ScanAccepted>(),
    );
    await pumpEventQueue();
  }
  return (backend, hub);
}

Future<void> _signIn(CustomerHub hub) async {
  await hub.context.login(_email, _password);
  await pumpEventQueue();
}

/// Signing in leaves the guest's table (a member is someone else): the member scans the table again to order.
Future<void> _signInAtTable(CustomerHub hub) async {
  await _signIn(hub);
  expect(hub.context.session, isNull);
  expect(
    await hub.context.scan('https://shop.example/q/$tableToken'),
    isA<ScanAccepted>(),
  );
  await pumpEventQueue();
}

Map<String, dynamic> _voucher({
  String id = 'v1',
  String code = 'GIAM20K',
  String discount = 'FixedAmount',
  num value = 20000,
  num? minimum = 100000,
  String status = 'Active',
  bool expired = false,
  int days = 30,
}) => {
  'id': id,
  'code': code,
  'type': 'Redeemed',
  'discountType': discount,
  'value': value,
  'minOrderAmount': minimum,
  'expiresAtUtc': DateTime.now()
      .toUtc()
      .add(Duration(days: days))
      .toIso8601String(),
  'status': status,
  'isExpired': expired,
  'branchId': null,
};

Map<String, dynamic> _order({
  String code = 'ORD-1',
  String status = 'Completed',
  String branch = branchQ3,
  int total = 70000,
  List<Map<String, dynamic>>? items,
}) => {
  'id': 'o-$code',
  'orderCode': code,
  'branchId': branch,
  'status': status,
  'finalAmount': total,
  'itemCount': 2,
  'createdAtUtc': '2026-11-20T03:00:00Z',
  'items': items,
};

void main() {
  group('sign in', () {
    test(
      'login, then the brand of this app is chosen, then the profile is read',
      () async {
        final (backend, hub) = await _hub();
        expect(hub.repository.capabilities.login, isTrue);
        await hub.context.login(' $_email ', _password);
        await pumpEventQueue();

        final calls = backend.paths;
        final login = calls.indexWhere((p) => p.contains('/auth/login'));
        final brand = calls.indexWhere((p) => p.contains('/auth/select-brand'));
        final profile = calls.indexWhere((p) => p.contains('/customers/me'));
        expect(login, greaterThanOrEqualTo(0));
        expect(brand, greaterThan(login));
        expect(profile, greaterThan(brand));
        expect(backend.chosenBrand, 'aicos-cashier-local');
        expect(
          backend
              .requestsTo('/auth/select-brand')
              .single
              .headers['Authorization'],
          startsWith('Bearer '),
        );

        final me = hub.context.identity!;
        expect(me.displayName, 'Nguyễn Thu Hà');
        expect(me.email, _email);
        expect(me.phone, '0901234567');
        expect(me.tier, 'Thành viên Bạc');
        expect(me.points, 120);
        expect(me.detailsKnown, isTrue);
        expect(me.birthday, DateTime(1998, 4, 14));
      },
    );

    test('a wrong password says so and signs nobody in', () async {
      final (backend, hub) = await _hub();
      await expectLater(
        hub.context.login(_email, 'sai-mat-khau'),
        throwsA(
          isA<CustomerApiException>().having(
            (e) => e.message,
            'message',
            'Email hoặc mật khẩu chưa đúng.',
          ),
        ),
      );
      expect(hub.context.identity, isNull);
      expect(backend.requestsTo('/auth/select-brand'), isEmpty);
    });

    test(
      'a staff account never becomes a customer identity and its session is ended',
      () async {
        final (backend, hub) = await _hub();
        await expectLater(
          hub.context.login('nhanvien@aicos.test', 'Nhanvien-123'),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.message,
              'message',
              contains('tài khoản nhân viên'),
            ),
          ),
        );
        expect(hub.context.identity, isNull);
        expect(backend.requestsTo('/auth/select-brand'), isEmpty);
        expect(
          backend.loggedOut,
          hasLength(1),
          reason: 'the opened session was revoked',
        );
        expect(backend.requestsTo('/customers/me'), isEmpty);
      },
    );

    group('sign up with an emailed code', () {
      const newEmail = 'moi@aicos.test';
      const newPassword = 'Matkhau-789';

      test(
        'register only asks for a code; the code then signs the new member in',
        () async {
          final (backend, hub) = await _hub();
          final pending = await hub.context.register(
            fullName: 'Lê Mới',
            email: ' $newEmail ',
            password: newPassword,
          );
          expect(pending.email, newEmail);
          expect(pending.expiresInSeconds, 600);
          expect(pending.resendAfterSeconds, 60);
          expect(
            hub.context.identity,
            isNull,
            reason: 'nobody is signed in before the code',
          );
          expect(backend.requestsTo('/auth/select-brand'), isEmpty);

          await hub.context.verifyRegistration(newEmail, '123456');
          await pumpEventQueue();
          expect(hub.context.identity, isNotNull);
          expect(backend.chosenBrand, 'aicos-cashier-local');
          expect(backend.requestsTo('/auth/register/verify'), hasLength(1));
        },
      );

      test(
        'a wrong code is refused in Vietnamese and signs nobody in',
        () async {
          final (backend, hub) = await _hub();
          await hub.context.register(
            fullName: 'Lê Mới',
            email: newEmail,
            password: newPassword,
          );
          await expectLater(
            hub.context.verifyRegistration(newEmail, '000000'),
            throwsA(
              isA<CustomerApiException>().having(
                (e) => e.message,
                'message',
                contains('Mã xác thực không đúng hoặc đã hết hạn'),
              ),
            ),
          );
          expect(hub.context.identity, isNull);
          expect(backend.requestsTo('/auth/select-brand'), isEmpty);
        },
      );

      test('after 5 wrong tries even the right code is refused', () async {
        final (_, hub) = await _hub();
        await hub.context.register(
          fullName: 'Lê Mới',
          email: newEmail,
          password: newPassword,
        );
        for (var i = 0; i < 5; i++) {
          await expectLater(
            hub.context.verifyRegistration(newEmail, '00000$i'),
            throwsA(isA<CustomerApiException>()),
          );
        }
        await expectLater(
          hub.context.verifyRegistration(newEmail, '123456'),
          throwsA(isA<CustomerApiException>()),
        );
        expect(hub.context.identity, isNull);
      });

      test('an email that has an account is refused', () async {
        final (_, hub) = await _hub();
        await expectLater(
          hub.context.register(
            fullName: 'Khách',
            email: _email,
            password: newPassword,
          ),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.message,
              'message',
              contains('đã có tài khoản'),
            ),
          ),
        );
      });

      test('the code can be asked for again', () async {
        final (backend, hub) = await _hub();
        await hub.context.register(
          fullName: 'Lê Mới',
          email: newEmail,
          password: newPassword,
        );
        final again = await hub.context.resendRegistration(newEmail);
        expect(again.resendAfterSeconds, 60);
        expect(backend.requestsTo('/auth/register/resend'), hasLength(1));
      });
    });

    test('empty fields are refused before any request', () async {
      final (backend, hub) = await _hub();
      await expectLater(
        hub.context.login('  ', ''),
        throwsA(isA<CustomerApiException>()),
      );
      expect(backend.requestsTo('/auth/login'), isEmpty);
    });

    test(
      'when only the customer service is down the member is signed in without tier and points',
      () async {
        final (backend, hub) = await _hub();
        backend.customerServiceDown = true;
        await _signIn(hub);
        final me = hub.context.identity!;
        expect(me.displayName, 'Nguyễn Thu Hà');
        expect(me.detailsKnown, isFalse);
        expect(me.tier, isEmpty);
        expect(
          me.points,
          0,
          reason: 'unknown, and the screen must not show it as a real zero',
        );
      },
    );

    test(
      'tier and points arrive later when the customer service recovers',
      () async {
        final (backend, hub) = await _hub();
        backend.customerServiceDown = true;
        await _signIn(hub);
        expect(hub.context.identity!.detailsKnown, isFalse);

        await hub.context
            .refreshIdentity(); // still down: nothing changes, nothing breaks
        expect(hub.context.identity!.detailsKnown, isFalse);

        backend.customerServiceDown = false;
        await hub.context.refreshIdentity();
        final me = hub.context.identity!;
        expect(me.detailsKnown, isTrue);
        expect(me.tier, 'Thành viên Bạc');
        expect(me.points, 120);
      },
    );

    test('server errors never leak their body', () async {
      final (backend, hub) = await _hub();
      backend.failNext('/auth/login', status: 500, code: 'boom');
      Object? error;
      try {
        await _signIn(hub);
      } on CustomerApiException catch (e) {
        error = e;
      }
      expect(error, isNotNull);
      expect(error.toString(), isNot(contains('SECRET-SERVER-DETAIL')));
      expect(hub.context.identity, isNull);
    });
  });

  group('profile', () {
    test(
      'saving sends the editable fields and shows what the server holds',
      () async {
        final (backend, hub) = await _hub();
        await _signIn(hub);
        await hub.context.updateProfile(
          name: '  Trần Văn B ',
          phone: '0912345678',
          birthday: DateTime(2000, 1, 2),
        );
        expect(backend.profileWrites, [
          {
            'fullName': 'Trần Văn B',
            'phone': '0912345678',
            'birthday': '2000-01-02',
          },
        ]);
        final me = hub.context.identity!;
        expect(me.displayName, 'Trần Văn B');
        expect(me.phone, '0912345678');
        expect(me.birthday, DateTime(2000, 1, 2));
        expect(
          me.points,
          120,
          reason: 'points are the server\'s, never edited here',
        );
      },
    );

    test('a refused save keeps the old profile and says why', () async {
      final (backend, hub) = await _hub();
      await _signIn(hub);
      backend.failNext('/customers/me', status: 500, code: 'boom');
      await expectLater(
        hub.context.updateProfile(name: 'Tên mới'),
        throwsA(isA<CustomerApiException>()),
      );
      expect(hub.context.identity!.displayName, 'Nguyễn Thu Hà');
    });
  });

  group('vouchers and history', () {
    test(
      'only usable vouchers are shown, with a title built from the discount',
      () async {
        final (backend, hub) = await _hub();
        backend.vouchers.addAll([
          _voucher(),
          _voucher(
            id: 'v2',
            code: 'GIAM10',
            discount: 'Percentage',
            value: 10,
            minimum: null,
          ),
          _voucher(id: 'v3', code: 'DADUNG', status: 'Redeemed'),
          _voucher(id: 'v4', code: 'HETHAN', expired: true),
          _voucher(id: 'v5', code: 'QUAKHU', days: -1),
        ]);
        await _signIn(hub);
        await pumpEventQueue();
        final vouchers = hub.account.vouchers;
        expect(vouchers.map((v) => v.code), ['GIAM20K', 'GIAM10']);
        expect(vouchers.first.title, 'Giảm 20.000đ');
        expect(vouchers.first.description, 'Cho đơn từ 100.000đ');
        expect(vouchers.last.title, 'Giảm 10%');
        expect(vouchers.last.description, 'Dùng cho mọi đơn hàng');
        expect(vouchers.any((v) => v.birthday), isFalse);
      },
    );

    test(
      'history shows real orders with the branch name, never a cancelled one',
      () async {
        final (backend, hub) = await _hub();
        backend.myOrders.addAll([
          _order(
            items: [
              {'productName': 'Latte', 'quantity': 2},
              {'productName': 'Trà đào', 'quantity': 1},
            ],
          ),
          _order(code: 'ORD-2', status: 'Cancelled'),
          _order(code: 'ORD-3', branch: 'b-khong-ro', total: 45000),
        ]);
        await _signIn(hub);
        await pumpEventQueue();
        final history = hub.account.history;
        expect(history.map((o) => o.code), ['ORD-1', 'ORD-3']);
        expect(history.first.branchName, isNotEmpty);
        expect(history.first.summary, '2× Latte, 1× Trà đào');
        expect(history.first.total, 70000);
        expect(history.last.branchName, 'Chưa cập nhật');
        expect(history.last.summary, '2 món');
      },
    );

    test(
      'an order placed after signing in appears in my orders without signing in again',
      () async {
        final (_, hub) = await _hub(seat: true);
        await _signInAtTable(hub);
        expect(hub.account.history, isEmpty);
        await hub.orders.addItem(
          CartItem(
            id: 'local',
            product: _latte,
            size: const ProductSize(name: '', extraPrice: 0),
            quantity: 1,
            toppings: const [],
          ),
        );
        final order = await hub.orders.submit();
        expect(order, isNotNull, reason: hub.orders.submitError);
        await pumpEventQueue();
        expect(hub.account.history.map((o) => o.code), [order!.code]);
      },
    );

    test('nothing is suggested: the Backend has no such service', () async {
      final (_, hub) = await _hub();
      await _signIn(hub);
      await pumpEventQueue();
      expect(hub.account.suggestedProductIds, isEmpty);
      expect(hub.account.status, LoadStatus.ready);
    });

    test(
      'another member\'s id is refused, so data can never be mixed',
      () async {
        final (_, hub) = await _hub();
        await _signIn(hub);
        await expectLater(
          hub.repository.vouchers('u-someone-else'),
          throwsA(isA<CustomerApiException>()),
        );
        await expectLater(
          hub.repository.history('u-someone-else'),
          throwsA(isA<CustomerApiException>()),
        );
      },
    );
  });

  group('tokens', () {
    test(
      'an expired access token is refreshed once and the call is retried',
      () async {
        final (backend, hub) = await _hub();
        backend.vouchers.add(_voucher());
        await _signIn(hub);
        await pumpEventQueue();
        expect(backend.refreshCalls, 0);

        backend.expireAccessTokens();
        final vouchers = await hub.repository.vouchers(
          hub.context.identity!.id,
        );
        expect(vouchers, hasLength(1));
        expect(backend.refreshCalls, 1);
      },
    );

    test('calls that fail together share one refresh', () async {
      final (backend, hub) = await _hub();
      await _signIn(hub);
      await pumpEventQueue();
      final id = hub.context.identity!.id;
      backend.expireAccessTokens();
      await Future.wait([
        hub.repository.vouchers(id),
        hub.repository.history(id),
        hub.repository.vouchers(id),
      ]);
      expect(backend.refreshCalls, 1);
    });

    test(
      'a refused refresh signs the member out and leaves the table and the cart alone',
      () async {
        final (backend, hub) = await _hub(seat: true);
        await _signInAtTable(hub);
        await pumpEventQueue();
        expect(
          await hub.orders.addItem(
            CartItem(
              id: 'local',
              product: _latte,
              size: const ProductSize(name: '', extraPrice: 0),
              quantity: 1,
              toppings: const [],
            ),
          ),
          AddResult.added,
        );
        final table = hub.context.session!.id;

        backend
          ..expireAccessTokens()
          ..refreshRefused = true;
        await expectLater(
          hub.repository.vouchers(hub.context.identity!.id),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.code,
              'code',
              MainCustomerRepository.accountExpiredCode,
            ),
          ),
        );
        await pumpEventQueue();

        expect(hub.context.identity, isNull);
        expect(hub.account.vouchers, isEmpty);
        expect(hub.context.session?.id, table, reason: 'the table is kept');
        expect(hub.orders.cartCount, 1, reason: 'the cart is kept');
      },
    );

    test(
      'an unreachable server during refresh keeps the member signed in',
      () async {
        final (backend, hub) = await _hub();
        await _signIn(hub);
        await pumpEventQueue();
        backend.expireAccessTokens();
        backend.failNext('/auth/refresh');
        await expectLater(
          hub.repository.vouchers(hub.context.identity!.id),
          throwsA(isA<CustomerApiException>()),
        );
        expect(hub.context.identity, isNotNull);
      },
    );
  });

  group('logout and the table', () {
    test(
      'logout drops personal data at once, revokes the session and leaves the table',
      () async {
        final (backend, hub) = await _hub(seat: true);
        backend.vouchers.add(_voucher());
        await _signInAtTable(hub);
        await pumpEventQueue();
        expect(hub.account.vouchers, isNotEmpty);
        await hub.orders.addItem(
          CartItem(
            id: 'local',
            product: _latte,
            size: const ProductSize(name: '', extraPrice: 0),
            quantity: 2,
            toppings: const [],
          ),
        );
        final table = hub.context.session!.id;

        hub.context.logout();
        expect(
          hub.context.identity,
          isNull,
          reason: 'gone before the server answers',
        );
        await pumpEventQueue();
        expect(hub.account.vouchers, isEmpty);
        expect(hub.account.history, isEmpty);
        expect(backend.loggedOut, hasLength(1));
        expect(
          hub.context.session,
          isNull,
          reason: 'a guest again: another table can be scanned',
        );
        expect(hub.orders.cartCount, 0);
        expect(table, isNotEmpty);
        await expectLater(
          hub.repository.vouchers('anyone'),
          throwsA(isA<CustomerApiException>()),
        );
      },
    );

    test(
      "signing in leaves the guest's table and cart, and sends or orders nothing",
      () async {
        final (backend, hub) = await _hub(seat: true);
        await hub.orders.addItem(
          CartItem(
            id: 'local',
            product: _latte,
            size: const ProductSize(name: '', extraPrice: 0),
            quantity: 1,
            toppings: const [],
          ),
        );
        final scans = backend.requestsTo('/qr/scan').length;
        final cartPuts = backend.requestsTo('/cart/items', 'PUT').length;
        await _signIn(hub);
        await pumpEventQueue();
        expect(
          backend.requestsTo('/qr/scan').length,
          scans,
          reason: 'no new scan',
        );
        expect(
          backend.requestsTo('/cart/items', 'PUT').length,
          cartPuts,
          reason: 'the cart is not sent again',
        );
        expect(
          hub.context.session,
          isNull,
          reason: "the table was the guest's",
        );
        expect(hub.orders.cartCount, 0, reason: "the cart was the guest's");
        expect(
          backend.requestsTo('/checkout'),
          isEmpty,
          reason: 'nothing is ordered by signing in',
        );
      },
    );

    test(
      'the checkout of a signed-in member carries the member token, a guest\'s does not',
      () async {
        final (backend, hub) = await _hub(seat: true);
        Future<void> orderOne() async {
          await hub.orders.addItem(
            CartItem(
              id: 'local',
              product: _latte,
              size: const ProductSize(name: '', extraPrice: 0),
              quantity: 1,
              toppings: const [],
            ),
          );
          expect(
            await hub.orders.submit(),
            isNotNull,
            reason: hub.orders.submitError,
          );
        }

        await orderOne();
        final guestHeaders = backend.requestsTo('/checkout').last.headers;
        final guestCartCalls = backend.requestsTo('/cart/items', 'PUT').length;
        expect(guestHeaders.containsKey('Authorization'), isFalse);
        expect(guestHeaders['X-Table-Session'], sessionToken);

        await _signInAtTable(hub);
        await pumpEventQueue();
        await orderOne();
        final memberHeaders = backend.requestsTo('/checkout').last.headers;
        expect(memberHeaders['Authorization'], startsWith('Bearer '));
        expect(
          memberHeaders['X-Table-Session'],
          sessionToken,
          reason: 'the table is still identified by its session token',
        );
        final cartCalls = backend.requestsTo('/cart/items', 'PUT');
        expect(
          cartCalls
              .take(guestCartCalls)
              .every((r) => !r.headers.containsKey('Authorization')),
          isTrue,
          reason: "a guest's cart calls carry no member token",
        );
        expect(
          cartCalls
              .skip(guestCartCalls)
              .every((r) => r.headers.containsKey('Authorization')),
          isTrue,
          reason:
              "a member's cart is their own, so every call says who they are",
        );
      },
    );
  });

  group('Demo', () {
    test('the Demo account still works and logging out is harmless', () async {
      final hub = newTestHub();
      addTearDown(hub.dispose);
      await hub.context.login(
        CustomerDemoFixtures.customer.email,
        CustomerDemoFixtures.customerPassword,
      );
      expect(hub.context.identity, isNotNull);
      await hub.context.updateProfile(name: 'Tên khác');
      expect(hub.context.identity!.displayName, 'Tên khác');
      hub.context.logout();
      expect(hub.context.identity, isNull);
    });
  });
}
