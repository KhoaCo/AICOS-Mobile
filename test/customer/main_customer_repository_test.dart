import 'dart:async';

import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_customer_fixtures.dart';

MainCustomerRepository _repo(
  MockClient client, {
  String tenant = 'aicos-cashier-local',
}) => MainCustomerRepository(
  MainBackendClient(baseUrl: Uri.parse('http://gateway.test'), client: client),
  tenantCode: tenant,
);

void main() {
  group('branches (public, anonymous, read-only)', () {
    test(
      'sends one anonymous GET and maps nullable fields without inventing data',
      () async {
        final log = RequestLog();
        final branches = await _repo(publicApi(log)).branches();
        expect(log.lines, [
          'GET /api/v1/identity/branches/active?tenantCode=aicos-cashier-local',
        ]);
        final request = log.requests.single;
        for (final secret in ['authorization', 'cookie', 'x-table-session']) {
          expect(request.headers.containsKey(secret), isFalse, reason: secret);
        }
        expect(branches.map((b) => b.id), [branchQ3, branchQ1, branchNew]);
        expect(branches[0].address, '1 Công trường Quốc Tế, Quận 3');
        expect(branches[0].phone, '028 3930 0000');
        expect(branches[0].hours, '07:00 – 22:30');
        expect(branches[1].address, isNull);
        expect(branches[1].phone, isNull);
        expect(branches[1].hours, 'Mở cửa từ 07:30');
        // blank strings count as missing; no hotline/hours default is ever filled in
        expect(branches[2].address, isNull);
        expect(branches[2].phone, isNull);
        expect(branches[2].hours, isNull);
      },
    );

    test('hours formatter covers every combination', () {
      expect(
        MainCustomerRepository.formatHours('06:05:00', '21:00:00'),
        '06:05 – 21:00',
      );
      expect(
        MainCustomerRepository.formatHours('06:05', null),
        'Mở cửa từ 06:05',
      );
      expect(
        MainCustomerRepository.formatHours(null, '21:00:00'),
        'Đóng cửa lúc 21:00',
      );
      expect(MainCustomerRepository.formatHours(null, null), isNull);
      expect(MainCustomerRepository.formatHours('abc', 5), isNull);
    });

    test(
      'tenant code is URL-encoded and a blank code asks for the brand list first',
      () async {
        final log = RequestLog();
        await _repo(publicApi(log), tenant: 'a b&c=d').branches();
        expect(
          log.requests.single.url.queryParameters['tenantCode'],
          'a b&c=d',
        );
        expect(log.requests.single.url.query, isNot(contains('&c=d')));
        // No brand in the build: like the web's shop list, the app reads the public brands; with none open it says so and asks nothing else.
        final none = RequestLog();
        await expectLater(
          _repo(publicApi(none), tenant: '  ').branches(),
          throwsA(isA<CustomerApiException>()),
        );
        expect(none.requests.map((r) => r.url.path), [
          '/api/v1/identity/public/brands',
        ]);
      },
    );

    test(
      'empty list, skips non-active, rejects duplicates and wrong shapes',
      () async {
        expect(
          await _repo(publicApi(RequestLog(), branches: [])).branches(),
          isEmpty,
        );
        final mixed = branchesJson()..[1]['status'] = 'Suspended';
        expect(
          (await _repo(
            publicApi(RequestLog(), branches: mixed),
          ).branches()).map((b) => b.id),
          [branchQ3, branchNew],
        );
        final dup = branchesJson()..add(branchesJson().first);
        await expectLater(
          _repo(publicApi(RequestLog(), branches: dup)).branches(),
          throwsA(isA<CustomerApiException>()),
        );
        await expectLater(
          _repo(
            publicApi(
              RequestLog(),
              override: (_) async => jsonOk({'not': 'a list'}),
            ),
          ).branches(),
          throwsA(isA<CustomerApiException>()),
        );
        await expectLater(
          _repo(
            publicApi(
              RequestLog(),
              override: (_) async => jsonOk([
                {'id': 5, 'name': 'bad id type'},
              ]),
            ),
          ).branches(),
          throwsA(isA<CustomerApiException>()),
        );
      },
    );

    for (final (status, expected) in [
      (401, 'chưa cho phép'),
      (403, 'chưa cho phép'),
      (404, 'Không tìm thấy'),
      (429, 'Quá nhiều yêu cầu'),
      (500, 'Hệ thống đang gặp sự cố'),
      (422, 'chưa hợp lệ'),
    ]) {
      test('HTTP $status → a Vietnamese message, never the raw body', () async {
        final client = publicApi(
          RequestLog(),
          override: (_) async =>
              http.Response('{"detail":"SECRET-BODY stack trace"}', status),
        );
        try {
          await _repo(client).branches();
          fail('expected an exception');
        } on CustomerApiException catch (e) {
          expect(e.message, contains(expected));
          expect(e.message, isNot(contains('SECRET-BODY')));
          expect(e.outcomeUnknown, isFalse);
        }
      });
    }

    test('timeout and offline are distinguished', () async {
      await expectLater(
        _repo(
          publicApi(
            RequestLog(),
            override: (_) async => throw TimeoutException('t'),
          ),
        ).branches(),
        throwsA(
          isA<CustomerApiException>().having(
            (e) => e.message,
            'm',
            contains('quá hạn'),
          ),
        ),
      );
      await expectLater(
        _repo(
          publicApi(
            RequestLog(),
            override: (_) async => throw http.ClientException('x'),
          ),
        ).branches(),
        throwsA(
          isA<CustomerApiException>().having(
            (e) => e.message,
            'm',
            contains('Không kết nối'),
          ),
        ),
      );
    });
  });

  group('catalog (public menu)', () {
    test(
      'uses the public route with the branch id and parses products, options and money',
      () async {
        final log = RequestLog();
        final data = await _repo(publicApi(log)).catalog(branchId: branchQ3);
        expect(log.lines, ['GET /api/v1/menu/public/branches/$branchQ3/menu']);
        expect(
          log.requests.single.headers.containsKey('authorization'),
          isFalse,
        );
        expect(data.products.map((p) => p.id), ['p1', 'p2', 'p3', 'p4', 'p5']);
        final p1 = data.products.first;
        expect(p1.price, 35000);
        expect(p1.categoryId, 'cat-coffee');
        expect(p1.categoryName, 'Cà phê');
        expect(p1.backendOptions, isTrue);
        expect(p1.available, isTrue);
        expect(p1.optionGroups.single.kind, ProductOptionGroupKind.size);
        expect(p1.optionGroups.single.singleChoice, isTrue);
        expect(p1.optionGroups.single.options.map((o) => (o.id, o.price)), [
          ('p1-s', 0),
          ('p1-l', 6000),
        ]);
        expect(
          data.products[2].price,
          45000,
          reason: 'a whole decimal such as 45000.0 is accepted',
        );
        expect(
          data.products[3].optionGroups.single.kind,
          ProductOptionGroupKind.other,
          reason: 'unknown enum value must not crash',
        );
        expect(data.products[4].optionGroups, isEmpty);
        expect(
          data.products[1].imageUrl,
          tinyPngDataUrl,
          reason: 'the picture is kept for the thumbnail to decode',
        );
      },
    );

    test(
      'rejects a menu for another branch, fractional money and wrong shapes',
      () async {
        await expectLater(
          _repo(
            publicApi(RequestLog(), menus: {branchQ3: menuJson(branchQ1)}),
          ).catalog(branchId: branchQ3),
          throwsA(isA<CustomerApiException>()),
        );
        final fractional = menuJson(branchQ3);
        ((fractional['categories'] as List).first['products'] as List)
                .first['price'] =
            35000.5;
        await expectLater(
          _repo(
            publicApi(RequestLog(), menus: {branchQ3: fractional}),
          ).catalog(branchId: branchQ3),
          throwsA(isA<CustomerApiException>()),
        );
        await expectLater(
          _repo(
            publicApi(RequestLog(), override: (_) async => jsonOk([1, 2])),
          ).catalog(branchId: branchQ3),
          throwsA(isA<CustomerApiException>()),
        );
      },
    );

    test(
      'no branch id makes no request; an empty menu is an empty catalog',
      () async {
        final log = RequestLog();
        await expectLater(
          _repo(publicApi(log)).catalog(),
          throwsA(isA<CustomerApiException>()),
        );
        expect(log.requests, isEmpty);
        final empty = await _repo(
          publicApi(
            RequestLog(),
            menus: {
              branchQ3: {'branchId': branchQ3, 'categories': <Object>[]},
            },
          ),
        ).catalog(branchId: branchQ3);
        expect(empty.products, isEmpty);
      },
    );

    test('a branch id with odd characters cannot change the path', () async {
      final log = RequestLog();
      await _repo(
        publicApi(
          log,
          override: (_) async =>
              jsonOk({'branchId': 'x/../y', 'categories': <Object>[]}),
        ),
      ).catalog(branchId: 'x/../y');
      expect(
        log.requests.single.url.path,
        '/api/v1/menu/public/branches/x%2F..%2Fy/menu',
      );
    });
  });

  group('what is never wired, and what stays off until the server confirms', () {
    test(
      'capabilities start browse-only (the public map is on); payment fails, and member data needs a sign-in, all without any request',
      () async {
        final log = RequestLog();
        final repo = _repo(publicApi(log));
        expect(repo.isDemo, isFalse);
        final caps = repo.capabilities;
        expect(
          [
            caps.browse,
            caps.featured,
            caps.scan,
            caps.cart,
            caps.orders,
            caps.notifications,
            caps.login,
            caps.map,
            caps.sharedCart,
          ],
          [true, false, false, false, false, false, false, true, false],
          reason:
              'ordering is off until refreshCapabilities says the server can do it',
        );
        final calls = <Future<Object?> Function()>[
          () => repo.requestPayment(
            sessionId: 's',
            method: PaymentMethod.cash,
            operationKey: 'k',
          ),
          () => repo.cancelPayment('s'),
        ];
        for (final call in calls) {
          await expectLater(
            call(),
            throwsA(
              isA<CustomerApiException>().having(
                (e) => e.message,
                'm',
                MainCustomerRepository.notAvailable,
              ),
            ),
          );
        }
        expect(await repo.banners(), isEmpty);
        // Without a sign-in there is no member data: refused at once, nothing sent, and no suggestions are invented.
        for (final call in <Future<Object?> Function()>[
          () => repo.vouchers('c'),
          () => repo.history('c'),
        ]) {
          await expectLater(
            call(),
            throwsA(
              isA<CustomerApiException>().having(
                (e) => e.code,
                'code',
                MainCustomerRepository.accountExpiredCode,
              ),
            ),
          );
        }
        expect(await repo.suggestedProductIds('c'), isEmpty);
        // A guest has no inbox on the server: an empty list, not an error, and nothing is sent.
        expect(await repo.notifications(), isEmpty);
        // A scan of something that is not a table QR code, and every table call before a scan, never reach the network.
        final scan = await repo.resolveQr('AICOS-QR');
        expect((scan as QrScanFailed).failure, QrFailure.invalidFormat);
        await expectLater(repo.bill('s'), throwsA(isA<CustomerApiException>()));
        expect(
          log.requests,
          isEmpty,
          reason:
              'no payment/notification endpoint is ever called, and nothing is sent before a valid scan',
        );
      },
    );
  });
}
