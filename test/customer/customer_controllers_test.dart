import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_notification_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

const _t05 = 'AICOS-DEMO-Q3-T05';
const _t14 = 'AICOS-DEMO-Q3-T14';

Future<CustomerHub> _hub({DemoCustomerRepository? repo}) async {
  final hub = newTestHub(repository: repo);
  await hub.start();
  return hub;
}

CartItem _drink(CustomerHub hub, {String id = 'p1', String note = ''}) {
  final product = hub.catalog.productById(id)!;
  return CartItem(
    id: '',
    product: product,
    size: product.sizes.first,
    quantity: 1,
    toppings: const [],
    sugar: product.supportsSugar ? '100%' : null,
    ice: product.supportsIce ? 'Bình thường' : null,
    note: note,
  );
}

Future<void> _scan(CustomerHub hub, [String code = _t05]) async {
  final outcome = await hub.context.scan(code);
  expect(outcome, isA<ScanAccepted>());
  await Future<void>.delayed(Duration.zero);
}

void main() {
  group('context & QR session (G3)', () {
    test(
      'before any scan the guest cannot order and nothing is written',
      () async {
        final hub = await _hub();
        expect(hub.context.canOrder, isFalse);
        final result = hub.orders.addToCart(_drink(hub));
        expect(result, AddResult.notScanned);
        expect(hub.orders.cart, isEmpty);
        expect(hub.orders.hasActivity, isFalse);
      },
    );

    test(
      'valid QR opens the session; invalid ones never touch the context',
      () async {
        final hub = await _hub();
        await _scan(hub);
        expect(hub.context.session?.tableCode, 'T05');
        expect(hub.context.canOrder, isTrue);
        for (final code in [
          'AICOS-DEMO-EXPIRED',
          'AICOS-DEMO-CLOSED',
          'AICOS-DEMO-LOCKED',
          'garbage',
        ]) {
          final outcome = await hub.context.scan(code);
          expect(outcome, isA<ScanFailed>(), reason: code);
          expect(hub.context.session?.tableCode, 'T05', reason: code);
        }
      },
    );

    test(
      'another table needs confirmation, and is refused while a cart exists',
      () async {
        final hub = await _hub();
        await _scan(hub);
        final other = await hub.context.scan(_t14);
        expect(other, isA<ScanNeedsConfirm>());
        expect(hub.context.session?.tableCode, 'T05');
        hub.orders.addToCart(_drink(hub));
        final blocked = await hub.context.scan(_t14);
        expect(blocked, isA<ScanBlocked>());
        expect(hub.context.session?.tableCode, 'T05');
        expect(hub.orders.cart, hasLength(1));
      },
    );

    test(
      'branch change is blocked by activity and never touches the cart',
      () async {
        final hub = await _hub();
        await _scan(hub);
        hub.orders.addToCart(_drink(hub));
        final other = CustomerDemoFixtures.branches.last;
        expect(hub.context.selectBranch(other), isFalse);
        expect(hub.context.branch?.id, 'q3');
        expect(hub.orders.cart, hasLength(1));
      },
    );

    test(
      'session of another branch is accepted only after confirmation',
      () async {
        final hub = await _hub();
        final outcome = await hub.context.scan('AICOS-DEMO-Q1-A03');
        expect(outcome, isA<ScanNeedsConfirm>());
        expect((outcome as ScanNeedsConfirm).otherBranch, isTrue);
        expect(hub.context.branch?.id, 'q3');
        hub.context.confirmScan(outcome);
        expect(hub.context.branch?.id, 'q1');
        expect(hub.context.canOrder, isTrue);
      },
    );
  });

  group('cart & idempotent submit (G3)', () {
    test(
      'same configuration merges, different note stays a separate line',
      () async {
        final hub = await _hub();
        await _scan(hub);
        hub.orders.addToCart(_drink(hub));
        hub.orders.addToCart(_drink(hub));
        expect(hub.orders.cart, hasLength(1));
        expect(hub.orders.cart.single.quantity, 2);
        hub.orders.addToCart(_drink(hub, note: 'ít sữa'));
        expect(hub.orders.cart, hasLength(2));
      },
    );

    test(
      'double tap and concurrent submits create exactly one order',
      () async {
        final repo = newDemoRepository();
        final hub = await _hub(repo: repo);
        await _scan(hub);
        hub.orders.addToCart(_drink(hub));
        final results = await Future.wait([
          hub.orders.submit(),
          hub.orders.submit(),
        ]);
        expect(results.whereType<GuestOrder>(), hasLength(1));
        expect(hub.orders.orders, hasLength(1));
        expect((await repo.bill(hub.context.session!.id)).orders, hasLength(1));
        expect(hub.orders.cart, isEmpty);
      },
    );

    test(
      'failed submit retries with the same key and creates one order',
      () async {
        final repo = newDemoRepository();
        final hub = await _hub(repo: repo);
        await _scan(hub);
        hub.orders.addToCart(_drink(hub));
        repo.scenario.update(nextSubmit: DemoFault.failBeforeApply);
        expect(await hub.orders.submit(), isNull);
        expect(hub.orders.submitState, SubmitState.failed);
        expect(hub.orders.cart, hasLength(1));
        final order = await hub.orders.submit();
        expect(order?.operationKey, 'op-1');
        expect(hub.orders.orders, hasLength(1));
      },
    );

    test('lost ACK is UNKNOWN, recovered by key, never sent twice', () async {
      final repo = newDemoRepository();
      final hub = await _hub(repo: repo);
      await _scan(hub);
      hub.orders.addToCart(_drink(hub));
      repo.scenario.update(nextSubmit: DemoFault.lostAck);
      await hub.orders.submit();
      expect(hub.orders.submitState, SubmitState.unknown);
      // The cart is frozen so the payload (and key) cannot change while the outcome is unknown.
      expect(hub.orders.cartEditable, isFalse);
      expect(hub.orders.addToCart(_drink(hub, id: 'p2')), AddResult.locked);
      final recovered = await hub.orders.submit();
      expect(recovered, isNotNull);
      expect(hub.orders.orders, hasLength(1));
      expect((await repo.bill(hub.context.session!.id)).orders, hasLength(1));
      expect(hub.orders.cart, isEmpty);
      expect(hub.orders.submitState, SubmitState.idle);
    });

    test('a paid session accepts no new lines at all', () async {
      final repo = newDemoRepository();
      final hub = await _hub(repo: repo);
      await _scan(hub);
      hub.orders.addToCart(_drink(hub));
      await hub.orders.submit();
      await hub.orders.requestPayment(PaymentMethod.cash);
      repo.confirmCash(hub.context.session!.id);
      expect(hub.orders.addToCart(_drink(hub)), AddResult.locked);
      expect(hub.orders.cart, isEmpty);
    });
  });

  group('orders, bill and payment (G5)', () {
    Future<(CustomerHub, DemoCustomerRepository)> ordered() async {
      final repo = newDemoRepository();
      final hub = await _hub(repo: repo);
      await _scan(hub);
      hub.orders.addToCart(_drink(hub));
      await hub.orders.submit();
      return (hub, repo);
    }

    test(
      'several rounds make one bill, snapshots survive a menu price change',
      () async {
        final (hub, repo) = await ordered();
        final first = hub.orders.bill!.total;
        repo.setProductPrice('p1', 99000);
        await hub.catalog.load();
        hub.orders.addToCart(_drink(hub, id: 'p2'));
        await hub.orders.submit();
        final bill = hub.orders.bill!;
        expect(bill.orders, hasLength(2));
        expect(bill.orders.first.total, first);
        expect(bill.total, bill.orders.fold<int>(0, (s, o) => s + o.total));
        expect(hub.orders.orders.map((o) => o.round), [2, 1]);
      },
    );

    test('cash waits for the cashier and is never paid by the guest', () async {
      final (hub, repo) = await ordered();
      expect(await hub.orders.requestPayment(PaymentMethod.cash), isTrue);
      final bill = hub.orders.bill!;
      expect(bill.attempt?.method, PaymentMethod.cash);
      expect(bill.attempt?.state, PaymentAttemptState.pending);
      expect(bill.paid, isFalse);
      // pending request locks more orders, a second request is refused
      expect(hub.orders.canOrderMore, isFalse);
      expect(await hub.orders.requestPayment(PaymentMethod.qr), isFalse);
      // "Kiểm tra lại" only reads
      await hub.orders.checkPayment();
      expect(hub.orders.bill!.paid, isFalse);
      expect(repo.confirmQr(hub.context.session!.id), isNotNull);
      expect(repo.confirmCash(hub.context.session!.id), isNull);
      expect(hub.orders.bill!.paid, isTrue);
    });

    test(
      'QR stays PENDING until the Demo driver confirms; failure reopens',
      () async {
        final (hub, repo) = await ordered();
        final id = hub.context.session!.id;
        await hub.orders.requestPayment(PaymentMethod.qr);
        await hub.orders.checkPayment();
        expect(hub.orders.bill!.attempt?.state, PaymentAttemptState.pending);
        expect(
          hub.orders.bill!.attempt?.qrPayload,
          startsWith('AICOS-DEMO-PAY'),
        );
        repo.failQr(id);
        expect(hub.orders.bill!.attempt?.state, PaymentAttemptState.failed);
        expect(hub.orders.canOrderMore, isTrue);
        expect(await hub.orders.requestPayment(PaymentMethod.qr), isTrue);
        repo.confirmQr(id);
        expect(hub.orders.bill!.paid, isTrue);
      },
    );

    test(
      'PAID does not close the session; once everything is served the phone leaves the paid table',
      () async {
        final (hub, repo) = await ordered();
        final id = hub.context.session!.id;
        await hub.orders.requestPayment(PaymentMethod.cash);
        repo.confirmCash(id);
        expect(hub.context.session?.status, TableSessionStatus.paid);
        expect(hub.orders.addToCart(_drink(hub)), AddResult.locked);
        expect(repo.closeSession(id), contains('chưa phục vụ'));
        expect(hub.context.session?.status, TableSessionStatus.paid);
        for (var i = 0; i < 3; i++) {
          repo.advanceAllOrders(id);
        }
        // Paid and served: the phone is done with the table, the orders move to Lịch sử.
        expect(hub.context.session, isNull);
        expect(hub.orders.finishedOrders.single.status, GuestOrderStatus.served);
        expect(repo.closeSession(id), isNull);
        expect(hub.orders.orders, isEmpty);
      },
    );

    test(
      'unknown payment result is recovered by reading, not by a new request',
      () async {
        final (hub, repo) = await ordered();
        repo.scenario.update(nextPayment: DemoFault.lostAck);
        await hub.orders.requestPayment(PaymentMethod.qr);
        expect(hub.orders.paymentState, PaymentUiState.unknown);
        await hub.orders.checkPayment();
        expect(hub.orders.paymentState, PaymentUiState.idle);
        expect(hub.orders.bill!.attempt?.state, PaymentAttemptState.pending);
        expect(
          (await repo.bill(hub.context.session!.id)).attempt?.operationKey,
          hub.orders.bill!.attempt?.operationKey,
        );
      },
    );

    test(
      'cancelling a pending request unlocks ordering, a confirmed one cannot be cancelled',
      () async {
        final (hub, repo) = await ordered();
        await hub.orders.requestPayment(PaymentMethod.cash);
        expect(await hub.orders.cancelPayment(), isTrue);
        expect(hub.orders.canOrderMore, isTrue);
        await hub.orders.requestPayment(PaymentMethod.cash);
        repo.confirmCash(hub.context.session!.id);
        expect(await hub.orders.cancelPayment(), isFalse);
      },
    );

    test(
      'duplicate and out-of-order events never duplicate or step backwards',
      () async {
        final (hub, repo) = await ordered();
        final id = hub.context.session!.id;
        final order = hub.orders.orders.single;
        repo.advanceOrder(order.id);
        repo.advanceOrder(order.id);
        expect(hub.orders.orders.single.status, GuestOrderStatus.ready);
        final notificationCount = hub.notifications.visible.length;
        repo.replayLastEvent();
        expect(hub.notifications.visible, hasLength(notificationCount));
        // an old RECEIVED snapshot arriving late is ignored
        hub.orders.onEvent(
          OrderChangedEvent(
            'late',
            order.withStatus(GuestOrderStatus.received, DateTime(2026)),
          ),
        );
        expect(hub.orders.orders.single.status, GuestOrderStatus.ready);
        expect(hub.orders.orders, hasLength(1));
        expect(id, isNotEmpty);
      },
    );
  });

  group('notifications scope (G6)', () {
    test(
      'order notifications belong to the session, personal promos to the customer',
      () async {
        final repo = newDemoRepository();
        final hub = await _hub(repo: repo);
        final notes = hub.notifications;
        final publicCount = notes.visible.length;
        expect(
          notes.visible.every(
            (n) => n.sessionId == null && n.customerId == null,
          ),
          isTrue,
        );
        await hub.context.login(
          CustomerDemoFixtures.customer.email,
          CustomerDemoFixtures.customerPassword,
        );
        expect(notes.visible.length, publicCount + 1);
        hub.context.logout();
        expect(notes.visible, hasLength(publicCount));
        await _scan(hub);
        hub.orders.addToCart(_drink(hub));
        await hub.orders.submit();
        expect(
          notes.visible.where((n) => n.kind == CustomerNotificationKind.order),
          hasLength(1),
        );
        repo.advanceAllOrders(hub.context.session!.id);
        expect(
          notes.visible.where((n) => n.kind == CustomerNotificationKind.order),
          hasLength(2),
        );
      },
    );

    test('read/unread, mark all, filters and badge count', () async {
      final hub = await _hub();
      final notes = hub.notifications;
      final unread = notes.unreadCount;
      expect(unread, greaterThan(0));
      notes.markRead(notes.visible.first.id);
      expect(notes.unreadCount, unread - 1);
      notes.setFilter(NotificationFilter.order);
      expect(notes.items, isEmpty);
      notes.setFilter(NotificationFilter.promo);
      expect(notes.items, isNotEmpty);
      notes.markAllRead();
      expect(notes.unreadCount, 0);
    });

    test(
      'deep links resolve for a live session and degrade safely otherwise',
      () async {
        final repo = newDemoRepository();
        final hub = await _hub(repo: repo);
        await _scan(hub);
        hub.orders.addToCart(_drink(hub));
        await hub.orders.submit();
        final note = hub.notifications.visible.firstWhere(
          (n) => n.orderId != null,
        );
        expect(
          hub.notifications.resolve(note).kind,
          NotificationTargetKind.order,
        );
        final id = hub.context.session!.id;
        await hub.orders.requestPayment(PaymentMethod.cash);
        repo.confirmCash(id);
        for (var i = 0; i < 3; i++) {
          repo.advanceAllOrders(id);
        }
        repo.closeSession(id);
        expect(
          hub.notifications.resolve(note).kind,
          NotificationTargetKind.expired,
        );
        hub.context.session = null;
        expect(
          hub.notifications.resolve(note).kind,
          NotificationTargetKind.expired,
        );
      },
    );
  });

  group('customer account (G7)', () {
    test(
      "login leaves the guest's table and cart (the member scans again); logout drops personal data and the table, signing in again brings the table back",
      () async {
        final repo = newDemoRepository();
        final hub = await _hub(repo: repo);
        await _scan(hub);
        hub.orders.addToCart(_drink(hub));
        final sessionId = hub.context.session!.id;
        await hub.context.login(
          CustomerDemoFixtures.customer.email,
          CustomerDemoFixtures.customerPassword,
        );
        await Future<void>.delayed(Duration.zero);
        expect(hub.context.isCustomer, isTrue);
        expect(hub.context.session, isNull, reason: "the table was the guest's");
        await _scan(hub);
        expect(hub.context.session?.id, sessionId);
        expect(
          hub.orders.cart,
          isEmpty,
          reason: "the cart was the guest's, not the member's",
        );
        expect(hub.account.vouchers, isNotEmpty);
        expect(hub.account.history, isNotEmpty);
        // The member orders from their own cart.
        hub.orders.addToCart(_drink(hub));
        await hub.orders.submit();
        expect(hub.orders.orders, hasLength(1));
        hub.context.logout();
        expect(hub.context.isCustomer, isFalse);
        expect(hub.account.vouchers, isEmpty);
        expect(hub.account.history, isEmpty);
        expect(hub.context.session, isNull, reason: 'a guest again');
        expect(hub.orders.orders, isEmpty);
        await hub.context.login(
          CustomerDemoFixtures.customer.email,
          CustomerDemoFixtures.customerPassword,
        );
        expect(
          hub.context.session?.id,
          sessionId,
          reason: 'the same member gets the table back',
        );
      },
    );

    test('wrong credentials are rejected without changing identity', () async {
      final hub = await _hub();
      await expectLater(
        hub.context.login('x@y.z', 'bad'),
        throwsA(isA<CustomerApiException>()),
      );
      expect(hub.context.isCustomer, isFalse);
    });
  });
}
