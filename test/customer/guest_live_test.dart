import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/services/customer/guest_live_channel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'table_ordering_fixtures.dart';

/// Short waits so the tests run in milliseconds; the app uses the defaults.
const _fast = LiveTiming(
  debounce: Duration(milliseconds: 20),
  poll: Duration(milliseconds: 80),
  safety: Duration(seconds: 5),
  retry: Duration(milliseconds: 150),
);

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

Future<void> _wait(Duration d) => Future<void>.delayed(d);

/// Waits until [done] holds (fails the test after two seconds): the watcher works on real timers.
Future<void> _until(bool Function() done, {String? reason}) async {
  final end = DateTime.now().add(const Duration(seconds: 2));
  while (!done()) {
    if (DateTime.now().isAfter(end)) {
      fail(reason ?? 'condition never became true');
    }
    await _wait(const Duration(milliseconds: 10));
  }
}

/// A guest seated at the table with one order already placed (Đã nhận đơn).
Future<(FakeTableBackend, CustomerHub)> _withOrder() async {
  FakeLiveChannel.failToConnect = false;
  final backend = FakeTableBackend();
  var n = 0;
  final hub = CustomerHub(
    repository: backend.repository(timing: _fast),
    newKey: () => 'op-live-${++n}',
  );
  addTearDown(() {
    FakeLiveChannel.failToConnect = false;
    hub.dispose();
  });
  await hub.start();
  await hub.context.scan('https://shop.example/q/$tableToken');
  await pumpEventQueue();
  final added = await hub.orders.addItem(
    CartItem(
      id: 'local',
      product: _latte,
      size: const ProductSize(name: '', extraPrice: 0),
      quantity: 1,
      toppings: const [],
    ),
  );
  expect(added, AddResult.added);
  expect(await hub.orders.submit(), isNotNull);
  return (backend, hub);
}

GuestOrderStatus? _statusOf(CustomerHub hub) =>
    hub.orders.orders.isEmpty ? null : hub.orders.orders.first.status;

void main() {
  group('live order status', () {
    test(
      'a hint from the hub makes the guest read the bill and see the new status by itself',
      () async {
        final (backend, hub) = await _withOrder();
        await _until(() => hub.live.value == LiveStatus.live);
        expect(_statusOf(hub), GuestOrderStatus.received);

        backend.kitchenSets('Preparing');
        backend.channels.last.orderChanged();

        await _until(
          () => _statusOf(hub) == GuestOrderStatus.preparing,
          reason: 'the status did not move to "Đang pha chế"',
        );
        // The hub only said "something changed": the data came from the REST bill.
        expect(backend.requestsTo('/session/bill', 'GET'), isNotEmpty);
      },
    );

    test('the hub URL carries the session token and the server base', () async {
      final (backend, _) = await _withOrder();
      final url = backend.channels.last.url;
      expect(url.host, 'gateway.test');
      expect(url.path, '/hubs/orders');
      expect(url.queryParameters['sessionToken'], sessionToken);
    });

    test('hints that arrive together cause one read, not many', () async {
      final (backend, hub) = await _withOrder();
      await _until(() => hub.live.value == LiveStatus.live);
      await _wait(const Duration(milliseconds: 120));
      final before = backend.requestsTo('/session/bill', 'GET').length;

      backend.kitchenSets('Ready');
      final channel = backend.channels.last;
      for (var i = 0; i < 6; i++) {
        channel.orderChanged();
      }
      await _until(() => _statusOf(hub) == GuestOrderStatus.ready);
      await _wait(const Duration(milliseconds: 120));
      final reads = backend.requestsTo('/session/bill', 'GET').length - before;
      expect(reads, 1);
    });

    test(
      'a status never goes backwards, even if a later read is older',
      () async {
        final (backend, hub) = await _withOrder();
        await _until(() => hub.live.value == LiveStatus.live);
        backend.kitchenSets('Completed');
        backend.channels.last.orderChanged();
        await _until(() => _statusOf(hub) == GuestOrderStatus.served);

        backend.kitchenSets('Preparing');
        backend.channels.last.orderChanged();
        await _wait(const Duration(milliseconds: 150));
        expect(_statusOf(hub), GuestOrderStatus.served);
      },
    );

    test(
      'when the channel drops the guest polls, and goes back to live on return',
      () async {
        final (backend, hub) = await _withOrder();
        await _until(() => hub.live.value == LiveStatus.live);

        backend.channels.last.drop();
        await _until(() => hub.live.value == LiveStatus.polling);

        // No hint can arrive, yet the status still moves because the app reads the bill itself.
        backend.kitchenSets('Preparing');
        await _until(
          () => _statusOf(hub) == GuestOrderStatus.preparing,
          reason: 'polling did not pick the change up',
        );

        backend.channels.last.back();
        await _until(() => hub.live.value == LiveStatus.live);
      },
    );

    test(
      'a hub that cannot be reached means polling, then it is retried',
      () async {
        FakeLiveChannel.failToConnect = true;
        final backend = FakeTableBackend();
        var n = 0;
        final hub = CustomerHub(
          repository: backend.repository(timing: _fast),
          newKey: () => 'op-live-${++n}',
        );
        addTearDown(() {
          FakeLiveChannel.failToConnect = false;
          hub.dispose();
        });
        await hub.start();
        await hub.context.scan('https://shop.example/q/$tableToken');
        await _until(() => hub.live.value == LiveStatus.polling);
        final opened = backend.channels.length;

        FakeLiveChannel.failToConnect = false;
        await _until(
          () => hub.live.value == LiveStatus.live,
          reason: 'the channel was never opened again',
        );
        expect(backend.channels.length, greaterThan(opened));
      },
    );

    test(
      'a failed read keeps what the guest sees and the next one recovers',
      () async {
        final (backend, hub) = await _withOrder();
        await _until(() => hub.live.value == LiveStatus.live);

        backend.failNext('/session/bill', status: 500);
        backend.kitchenSets('Preparing');
        backend.channels.last.orderChanged();
        await _wait(const Duration(milliseconds: 100));
        expect(_statusOf(hub), GuestOrderStatus.received);
        expect(hub.orders.orders, hasLength(1));

        backend.channels.last.orderChanged();
        await _until(() => _statusOf(hub) == GuestOrderStatus.preparing);
      },
    );

    test('the table closing is seen through the same read', () async {
      final (backend, hub) = await _withOrder();
      await _until(() => hub.live.value == LiveStatus.live);
      backend.sessionOpen = false;
      backend.channels.last.sessionClosed();
      await _until(
        () => hub.context.session?.status == TableSessionStatus.closed,
        reason: 'the session was not marked closed',
      );
    });

    test('the bill being frozen locks ordering without a reopen', () async {
      final (backend, hub) = await _withOrder();
      await _until(() => hub.live.value == LiveStatus.live);
      expect(hub.context.canOrder, isTrue);
      backend.frozen = true;
      backend.channels.last.orderChanged();
      await _until(
        () => hub.context.session?.checkoutLocked == true,
        reason: 'the freeze was not noticed',
      );
      expect(hub.context.canOrder, isFalse);
    });

    test(
      'leaving the table stops following it and closes the channel',
      () async {
        final (backend, hub) = await _withOrder();
        await _until(() => hub.live.value == LiveStatus.live);
        final channel = backend.channels.last;

        hub.repository.watchSession(null);
        await _until(() => hub.live.value == LiveStatus.off);
        expect(channel.stopped, isTrue);

        final reads = backend.requestsTo('/session/bill', 'GET').length;
        await _wait(const Duration(milliseconds: 250));
        expect(backend.requestsTo('/session/bill', 'GET').length, reads);
      },
    );

    test('following the same table twice opens one channel', () async {
      final (backend, hub) = await _withOrder();
      await _until(() => hub.live.value == LiveStatus.live);
      final opened = backend.channels.length;
      final id = hub.context.session!.id;
      hub.repository.watchSession(id);
      hub.repository.watchSession(id);
      await _wait(const Duration(milliseconds: 50));
      expect(backend.channels.length, opened);
    });

    test('Demo has nothing to follow', () {
      final hub = CustomerHub.forApp();
      addTearDown(hub.dispose);
      expect(hub.live.value, LiveStatus.off);
      hub.repository.watchSession('any');
      expect(hub.live.value, LiveStatus.off);
    });
  });
}
