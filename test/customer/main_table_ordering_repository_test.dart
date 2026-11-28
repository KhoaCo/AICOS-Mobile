import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'main_customer_fixtures.dart';
import 'table_ordering_fixtures.dart';

Future<(FakeTableBackend, MainCustomerRepository, TableSession)>
_scanned() async {
  final backend = FakeTableBackend();
  final repo = backend.repository();
  final result = await repo.resolveQr('https://shop.example/q/$tableToken');
  return (backend, repo, (result as QrScanOk).session);
}

void main() {
  group('capabilities come from the server, never from a guess', () {
    test('only a complete answer turns table ordering on', () async {
      final backend = FakeTableBackend();
      final repo = backend.repository();
      expect(repo.capabilities.scan, isFalse, reason: 'off until asked');
      await repo.refreshCapabilities();
      final caps = repo.capabilities;
      expect(
        [caps.browse, caps.scan, caps.cart, caps.orders, caps.sharedCart],
        [true, true, true, true, true],
      );
      expect([caps.featured, caps.map], [false, false]);
      expect(
        caps.notifications,
        isTrue,
        reason:
            'guest notifications are made on the phone, the member inbox comes from the server',
      );
      expect(
        caps.login,
        isTrue,
        reason: 'the member account comes with table ordering',
      );
    });

    for (final missing in [
      'idempotentCheckout',
      'cartVersion',
      'orderByKey',
      'cartUpsert',
      'guestBillLater',
    ]) {
      test('without $missing ordering stays off', () async {
        final backend = FakeTableBackend()
          ..capabilities = {
            'idempotentCheckout': true,
            'cartVersion': true,
            'orderByKey': true,
            'cartUpsert': true,
            'guestBillLater': true,
            missing: false,
          };
        final repo = backend.repository();
        await repo.refreshCapabilities();
        expect(repo.capabilities.scan, isFalse);
        expect(repo.capabilities.cart, isFalse);
        expect(repo.capabilities.browse, isTrue);
      });
    }

    test(
      'a server without the endpoint is browse-only; a hiccup keeps the last answer',
      () async {
        final backend = FakeTableBackend();
        final repo = backend.repository();
        await repo.refreshCapabilities();
        expect(repo.capabilities.scan, isTrue);
        backend.failNext('/capabilities'); // lost connection
        await repo.refreshCapabilities();
        expect(
          repo.capabilities.scan,
          isTrue,
          reason: 'network error: unchanged',
        );
        backend.capabilities = null; // 404
        await repo.refreshCapabilities();
        expect(repo.capabilities.scan, isFalse);
      },
    );
  });

  group('scan', () {
    test(
      'sends only the token (never the URL), anonymous, and keeps the session token in memory',
      () async {
        final backend = FakeTableBackend();
        final repo = backend.repository();
        final result = await repo.resolveQr(
          'https://evil.example/q/$tableToken',
        );
        expect(result, isA<QrScanOk>());
        final ok = result as QrScanOk;
        expect(ok.session.id, backend.sessionId);
        expect(ok.session.tableCode, 'A05');
        expect(ok.session.floorLabel, 'Tầng trệt');
        expect(ok.session.branchId, branchQ3);
        expect(ok.branch.id, branchQ3);
        final scan = backend.requestsTo('/qr/scan').single;
        expect(scan.method, 'POST');
        expect(
          scan.url.host,
          'gateway.test',
          reason: 'the host of the QR is never used',
        );
        expect(scan.body, '{"qrToken":"$tableToken"}');
        expect(
          scan.headers.containsKey(MainCustomerRepository.sessionHeader),
          isFalse,
        );
        expect(scan.headers.containsKey('authorization'), isFalse);
        // The session token is sent on later calls, in the header only: never in a URL or a body.
        await repo.sharedCart(backend.sessionId);
        final cart = backend.requestsTo('/qr/cart').single;
        expect(
          cart.headers[MainCustomerRepository.sessionHeader],
          sessionToken,
        );
        expect(cart.url.toString().contains(sessionToken), isFalse);
        expect(backend.paths.any((p) => p.contains(sessionToken)), isFalse);
      },
    );

    test('text that is not a table QR makes no request', () async {
      final backend = FakeTableBackend();
      final repo = backend.repository();
      for (final bad in ['', 'AICOS-QR-T05', 'https://x.example/', 'hello']) {
        final result = await repo.resolveQr(bad);
        expect((result as QrScanFailed).failure, QrFailure.invalidFormat);
      }
      expect(backend.log.requests, isEmpty);
    });

    test(
      'an unknown table, and a table that cannot take orders, say so',
      () async {
        final backend = FakeTableBackend();
        final repo = backend.repository();
        final unknown = await repo.resolveQr('f' * 32);
        expect((unknown as QrScanFailed).failure, QrFailure.invalidFormat);
        backend.tableOrderingClosed = true;
        final closed = await repo.resolveQr(tableToken);
        expect((closed as QrScanFailed).failure, QrFailure.orderingClosed);
        expect(closed.message, isNot(contains('SECRET')));
      },
    );

    test('a lost connection is an error, not a fake table', () async {
      final backend = FakeTableBackend()..failNext('/qr/scan');
      await expectLater(
        backend.repository().resolveQr(tableToken),
        throwsA(isA<CustomerApiException>()),
      );
    });
  });

  group('without a scan nothing is sent', () {
    test('every table call refuses before any request', () async {
      final backend = FakeTableBackend();
      final repo = backend.repository();
      for (final call in <Future<Object?> Function()>[
        () => repo.sharedCart('x'),
        () => repo.upsertSharedCartLine(
          sessionId: 'x',
          productId: latteId,
          quantity: 1,
        ),
        () => repo.setSharedCartQuantity(
          sessionId: 'x',
          lineId: 'l',
          quantity: 1,
        ),
        () => repo.bill('x'),
        () => repo.refreshSession('x'),
        () => repo.findOrderByKey('x', 'key-key-key'),
      ]) {
        await expectLater(
          call(),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.code,
              'code',
              'qr.session_invalid',
            ),
          ),
        );
      }
      expect(backend.log.requests, isEmpty);
    });
  });

  group('shared cart', () {
    test('reads the cart of the table with its version and options', () async {
      final (backend, repo, session) = await _scanned();
      backend.otherPhoneSets(latteId, 2);
      final cart = await repo.sharedCart(session.id);
      expect(cart.lines.single.productId, latteId);
      expect(cart.lines.single.quantity, 2);
      expect(cart.lines.single.unitPrice, 35000);
      expect(cart.total, 70000);
      expect(cart.itemCount, 2);
      expect(cart.version, isNotEmpty);
    });

    test(
      'upsert sets an absolute quantity, so repeating it changes nothing',
      () async {
        final (backend, repo, session) = await _scanned();
        for (var i = 0; i < 3; i++) {
          await repo.upsertSharedCartLine(
            sessionId: session.id,
            productId: latteId,
            quantity: 2,
            note: 'ít đá',
            optionIds: const [sizeLId],
          );
        }
        final cart = await repo.sharedCart(session.id);
        expect(cart.lines, hasLength(1));
        expect(cart.lines.single.quantity, 2);
        expect(cart.lines.single.optionIds, [sizeLId]);
        expect(cart.lines.single.note, 'ít đá');
        expect(
          backend.requestsTo('/cart/items', 'PUT').first.body,
          contains('"quantity":2'),
        );
      },
    );

    test('setting a quantity by line id, and 0 removes the line', () async {
      final (backend, repo, session) = await _scanned();
      final first = await repo.upsertSharedCartLine(
        sessionId: session.id,
        productId: teaId,
        quantity: 1,
      );
      final lineId = first.lines.single.lineId;
      final changed = await repo.setSharedCartQuantity(
        sessionId: session.id,
        lineId: lineId,
        quantity: 4,
      );
      expect(changed.lines.single.quantity, 4);
      final removed = await repo.setSharedCartQuantity(
        sessionId: session.id,
        lineId: lineId,
        quantity: 0,
      );
      expect(removed.isEmpty, isTrue);
      expect(backend.cartQuantities, isEmpty);
    });

    test(
      'an unavailable product and a dead session are explained by code',
      () async {
        final (backend, repo, session) = await _scanned();
        await expectLater(
          repo.upsertSharedCartLine(
            sessionId: session.id,
            productId: 'p-unknown',
            quantity: 1,
          ),
          throwsA(
            isA<CustomerApiException>()
                .having((e) => e.code, 'code', 'qr.item_unavailable')
                .having((e) => e.message, 'message', contains('không còn bán')),
          ),
        );
        backend.failNext('/cart', status: 401, code: 'qr.session_invalid');
        await expectLater(
          repo.sharedCart(session.id),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.message,
              'message',
              contains('quét lại'),
            ),
          ),
        );
      },
    );
  });

  group('checkout', () {
    test('sends the key and the cart version, and returns the order', () async {
      final (backend, repo, session) = await _scanned();
      final cart = await repo.upsertSharedCartLine(
        sessionId: session.id,
        productId: latteId,
        quantity: 2,
      );
      final order = await repo.submitOrder(
        session: session,
        operationKey: 'op-key-0001',
        lines: const [],
        note: 'ít ngọt',
        cartVersion: cart.version,
      );
      final request = backend.requestsTo('/qr/checkout').single;
      expect(request.headers['Idempotency-Key'], 'op-key-0001');
      expect(
        request.headers[MainCustomerRepository.sessionHeader],
        sessionToken,
      );
      expect(request.body, contains('"cartVersion":"${cart.version}"'));
      expect(request.body, contains('"note":"ít ngọt"'));
      expect(order.code, 'AIC-1001');
      expect(order.sessionId, session.id);
      expect(order.round, 1);
      expect(order.total, 70000);
      expect(order.status, GuestOrderStatus.received);
      expect(order.operationKey, 'op-key-0001');
      expect(order.lines.single.name, 'Latte');
    });

    test(
      'the same key again returns the same order and creates no second one',
      () async {
        final (backend, repo, session) = await _scanned();
        await repo.upsertSharedCartLine(
          sessionId: session.id,
          productId: latteId,
          quantity: 1,
        );
        final a = await repo.submitOrder(
          session: session,
          operationKey: 'op-key-0002',
          lines: const [],
        );
        final b = await repo.submitOrder(
          session: session,
          operationKey: 'op-key-0002',
          lines: const [],
        );
        expect(b.id, a.id);
        expect(backend.orders, hasLength(1));
      },
    );

    test(
      'a lost answer is an unknown outcome and by-key recovers the order',
      () async {
        final (backend, repo, session) = await _scanned();
        await repo.upsertSharedCartLine(
          sessionId: session.id,
          productId: latteId,
          quantity: 1,
        );
        backend.loseNextCheckoutAnswer = true;
        await expectLater(
          repo.submitOrder(
            session: session,
            operationKey: 'op-key-0003',
            lines: const [],
          ),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.outcomeUnknown,
              'unknown',
              isTrue,
            ),
          ),
        );
        final found = await repo.findOrderByKey(session.id, 'op-key-0003');
        expect(found, isNotNull);
        expect(found!.code, 'AIC-1001');
        expect(
          backend.orders,
          hasLength(1),
          reason: 'the order exists exactly once',
        );
      },
    );

    test(
      'a server error on checkout is unknown; a clear refusal is not',
      () async {
        final (backend, repo, session) = await _scanned();
        await repo.upsertSharedCartLine(
          sessionId: session.id,
          productId: latteId,
          quantity: 1,
        );
        backend.failNext(
          '/qr/checkout',
          status: 503,
          code: 'dependency_unavailable',
        );
        await expectLater(
          repo.submitOrder(
            session: session,
            operationKey: 'op-key-0004',
            lines: const [],
          ),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.outcomeUnknown,
              'unknown',
              isTrue,
            ),
          ),
        );
        backend.failNext(
          '/qr/checkout',
          status: 422,
          code: 'qr.cart_has_problems',
        );
        await expectLater(
          repo.submitOrder(
            session: session,
            operationKey: 'op-key-0005',
            lines: const [],
          ),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.outcomeUnknown,
              'unknown',
              isFalse,
            ),
          ),
        );
      },
    );

    test(
      'each refusal has its own message, chosen from the code and never from the server text',
      () async {
        final (backend, repo, session) = await _scanned();
        final cases = {
          'qr.cart_changed': 'vừa thay đổi',
          'qr.cart_empty': 'Giỏ hàng trống',
          'billing.session_frozen': 'thanh toán',
          'order.cancel_pending': 'thanh toán',
          'qr.session_closed': 'quét lại',
          'qr.session_already_settled': 'đã thanh toán',
          'qr.cart_has_problems': 'không còn bán',
        };
        var n = 0;
        for (final entry in cases.entries) {
          backend.failNext('/qr/checkout', status: 409, code: entry.key);
          try {
            await repo.submitOrder(
              session: session,
              operationKey: 'op-key-refusal-${n++}',
              lines: const [],
            );
            fail('expected a refusal for ${entry.key}');
          } on CustomerApiException catch (e) {
            expect(e.code, entry.key);
            expect(e.message, contains(entry.value), reason: entry.key);
            expect(e.message, isNot(contains('SECRET')));
            expect(e.outcomeUnknown, isFalse);
          }
        }
      },
    );

    test(
      'a cart that changed since it was reviewed is refused with qr.cart_changed',
      () async {
        final (backend, repo, session) = await _scanned();
        final reviewed = await repo.upsertSharedCartLine(
          sessionId: session.id,
          productId: latteId,
          quantity: 1,
        );
        backend.otherPhoneSets(teaId, 3); // the other phone adds something
        await expectLater(
          repo.submitOrder(
            session: session,
            operationKey: 'op-key-0006',
            lines: const [],
            cartVersion: reviewed.version,
          ),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.code,
              'code',
              'qr.cart_changed',
            ),
          ),
        );
        expect(backend.orders, isEmpty);
        expect(backend.cartQuantities, {
          latteId: 1,
          teaId: 3,
        }, reason: 'nothing was lost');
      },
    );
  });

  group('find by key', () {
    test('unknown key → null, pending → unknown outcome', () async {
      final (backend, repo, session) = await _scanned();
      expect(await repo.findOrderByKey(session.id, 'never-sent-0001'), isNull);
      backend.pendingLookup = true;
      await expectLater(
        repo.findOrderByKey(session.id, 'op-key-0007'),
        throwsA(
          isA<CustomerApiException>()
              .having((e) => e.outcomeUnknown, 'unknown', isTrue)
              .having((e) => e.code, 'code', 'qr.operation_pending'),
        ),
      );
    });
  });

  group('bill and session', () {
    test('rounds, statuses and totals; the guest never pays', () async {
      final (backend, repo, session) = await _scanned();
      for (var i = 0; i < 2; i++) {
        await repo.upsertSharedCartLine(
          sessionId: session.id,
          productId: latteId,
          quantity: i + 1,
        );
        await repo.submitOrder(
          session: session,
          operationKey: 'op-round-000$i',
          lines: const [],
        );
      }
      backend.orders[0]['status'] = 'Preparing';
      backend.orders[1]['status'] = 'Completed';
      final bill = await repo.bill(session.id);
      expect(bill.orders.map((o) => o.round), [1, 2]);
      expect(bill.orders.map((o) => o.status), [
        GuestOrderStatus.preparing,
        GuestOrderStatus.served,
      ]);
      expect(bill.total, 35000 + 70000);
      expect(bill.paid, isFalse);
      expect(bill.attempt, isNull);
    });

    test(
      'Backend order statuses map forward only to what the guest sees',
      () async {
        final (backend, repo, session) = await _scanned();
        await repo.upsertSharedCartLine(
          sessionId: session.id,
          productId: latteId,
          quantity: 1,
        );
        await repo.submitOrder(
          session: session,
          operationKey: 'op-status-0001',
          lines: const [],
        );
        final expected = {
          'Pending': GuestOrderStatus.received,
          'Confirmed': GuestOrderStatus.received,
          'Preparing': GuestOrderStatus.preparing,
          'Ready': GuestOrderStatus.ready,
          'Completed': GuestOrderStatus.served,
          'Cancelled': GuestOrderStatus.cancelled,
          'NoShow': GuestOrderStatus.cancelled,
          'Unfulfillable': GuestOrderStatus.cancelled,
          'SomethingNew': GuestOrderStatus.received,
        };
        for (final entry in expected.entries) {
          backend.orders.single['status'] = entry.key;
          expect(
            (await repo.bill(session.id)).orders.single.status,
            entry.value,
            reason: entry.key,
          );
        }
      },
    );

    test('the session follows the bill: open, locked, paid, closed', () async {
      final (backend, repo, session) = await _scanned();
      expect(
        (await repo.refreshSession(session.id)).status,
        TableSessionStatus.open,
      );
      backend.frozen = true;
      final locked = await repo.refreshSession(session.id);
      expect(locked.checkoutLocked, isTrue);
      expect(locked.acceptsOrders, isFalse);
      backend.frozen = false;
      backend.sessionOpen = false;
      expect(
        (await repo.refreshSession(session.id)).status,
        TableSessionStatus.closed,
      );
    });

    test('data the app cannot read is one honest message', () async {
      final (backend, repo, session) = await _scanned();
      backend.failNext('/session/bill'); // not a Backend answer at all
      await expectLater(
        repo.bill(session.id),
        throwsA(isA<CustomerApiException>()),
      );
    });
  });

  test('payment and bill request stay unwired', () async {
    final (backend, repo, session) = await _scanned();
    final before = backend.log.requests.length;
    for (final call in <Future<Object?> Function()>[
      () => repo.requestPayment(
        sessionId: session.id,
        method: PaymentMethod.cash,
        operationKey: 'k',
      ),
      () => repo.cancelPayment(session.id),
    ]) {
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
    expect(
      backend.log.requests.length,
      before,
      reason: 'no payment/bill/notification endpoint is ever called',
    );
  });
}
