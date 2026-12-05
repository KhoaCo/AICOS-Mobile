import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_notification_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/services/customer/guest_live_channel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// R6: notifications. A guest is told on this phone about the changes of the table; a signed-in member reads the inbox of the server. The two
// are never shown together. Fake Backend only: the live run on the isolated stack is the evidence about the real server.

const _fast = LiveTiming(
  debounce: Duration(milliseconds: 20),
  poll: Duration(milliseconds: 80),
  safety: Duration(seconds: 5),
  retry: Duration(milliseconds: 150),
);

const _member = 'khach@aicos.test';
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

Future<void> _until(bool Function() done, String what) async {
  final end = DateTime.now().add(const Duration(seconds: 3));
  while (!done()) {
    if (DateTime.now().isAfter(end)) fail('timed out waiting for $what');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<CustomerHub> _hub(FakeTableBackend backend, {bool seat = false}) async {
  var n = 0;
  final hub = CustomerHub(
    repository: backend.repository(timing: _fast),
    newKey: () => 'op-note-${++n}',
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
  return hub;
}

Future<GuestOrder> _order(CustomerHub hub) async {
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
  final order = await hub.orders.submit();
  expect(order, isNotNull, reason: hub.orders.submitError);
  return order!;
}

Future<void> _signIn(
  CustomerHub hub, [
  String email = _member,
  String pw = 'Matkhau-123',
]) async {
  final seated = hub.context.session != null;
  await hub.context.login(email, pw);
  await pumpEventQueue();
  // Signing in leaves the guest's table (a member is someone else): a member who sits there scans it again.
  if (seated) {
    expect(hub.context.session, isNull);
    expect(
      await hub.context.scan('https://shop.example/q/$tableToken'),
      isA<ScanAccepted>(),
    );
    await pumpEventQueue();
  }
}

List<String> _titles(CustomerHub hub) =>
    hub.notifications.items.map((n) => n.title).toList();

void main() {
  group('a guest', () {
    test(
      'is told on this phone about each change of the table, once',
      () async {
        final backend = FakeTableBackend();
        final hub = await _hub(backend, seat: true);
        await _order(hub);
        await _until(
          () => _titles(hub).contains('Đã nhận đơn'),
          'the placed order',
        );
        expect(hub.notifications.unreadCount, 1);

        backend.kitchenSets('Preparing');
        backend.channels.last.orderChanged();
        await _until(
          () => _titles(hub).contains('Đang pha chế'),
          'the kitchen starts',
        );
        backend.channels.last
            .orderChanged(); // the same status again is the same notification
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(_titles(hub).where((t) => t == 'Đang pha chế'), hasLength(1));

        backend.kitchenSets('Completed');
        backend.channels.last.orderChanged();
        await _until(() => _titles(hub).contains('Đã phục vụ'), 'served');
        expect(
          hub.notifications.items.first.title,
          'Đã phục vụ',
          reason: 'newest first',
        );
        expect(hub.notifications.unreadCount, 3);

        hub.notifications.markRead(hub.notifications.items.first.id);
        expect(hub.notifications.unreadCount, 2);
        await hub.notifications.markAllRead();
        expect(hub.notifications.unreadCount, 0);
        expect(
          backend.readAllCalls,
          0,
          reason: 'a guest has no inbox on the server',
        );
        expect(backend.requestsTo('/customers/me'), isEmpty);
      },
    );

    test(
      'is not flooded with the old orders of a table that has history',
      () async {
        final backend = FakeTableBackend();
        final first = await _hub(backend, seat: true);
        await _order(first);
        backend.kitchenSets('Completed');
        await first.orders.refresh();

        // Another phone scans the same table later: the order that is already served is not news.
        final second = await _hub(backend, seat: true);
        await _until(
          () => second.repository.liveStatus.value == LiveStatus.live,
          'the channel',
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(second.notifications.items, isEmpty);
      },
    );

    test('is told when the table has paid', () async {
      final backend = FakeTableBackend();
      final hub = await _hub(backend, seat: true);
      await _order(hub);
      await _until(
        () => _titles(hub).contains('Đã nhận đơn'),
        'the placed order',
      );
      backend.paidInFull = true;
      backend.channels.last.orderChanged();
      await _until(
        () => _titles(hub).contains('Bàn đã thanh toán'),
        'the payment',
      );
    });

    test('has no inbox and no error', () async {
      final backend = FakeTableBackend();
      final hub = await _hub(backend, seat: true);
      await hub.notifications.load();
      expect(hub.notifications.status, LoadStatus.ready);
      expect(hub.notifications.items, isEmpty);
    });
  });

  group('a member', () {
    test(
      'reads the inbox of the server, newest first, with its read state',
      () async {
        final backend = FakeTableBackend();
        backend.notifyMember(
          _member,
          'Đang pha chế',
          'Đơn AIC-1001 đang được pha chế.',
          read: true,
        );
        backend.notifyMember(
          _member,
          'Đã pha xong',
          'Đơn AIC-1001 đã pha xong.',
        );
        final hub = await _hub(backend);
        await _signIn(hub);
        await _until(
          () => hub.notifications.status == LoadStatus.ready,
          'the inbox',
        );
        expect(_titles(hub), ['Đã pha xong', 'Đang pha chế']);
        expect(hub.notifications.unreadCount, 1);
        expect(
          hub.notifications.items.first.message,
          'Đơn AIC-1001 đã pha xong.',
        );
        expect(hub.notifications.items.first.orderId, isNotNull);
      },
    );

    test(
      'never sees the notifications this phone made for a guest, and signing out leaves the table',
      () async {
        final backend = FakeTableBackend();
        backend.notifyMember(
          _member,
          'Hộp thư thành viên',
          'Chỉ của thành viên.',
        );
        final hub = await _hub(backend, seat: true);
        await _order(hub);
        await _until(
          () => _titles(hub).contains('Đã nhận đơn'),
          'the guest notification',
        );

        await _signIn(hub);
        await _until(
          () => _titles(hub).contains('Hộp thư thành viên'),
          'the member inbox',
        );
        expect(_titles(hub), [
          'Hộp thư thành viên',
        ], reason: 'one source only, nothing doubled');

        hub.context.logout();
        await pumpEventQueue();
        expect(
          _titles(hub),
          isNot(contains('Hộp thư thành viên')),
          reason: 'the member inbox goes',
        );
        expect(hub.context.session, isNull, reason: 'a guest again');
      },
    );

    test('marks one read on the server and shows it read at once', () async {
      final backend = FakeTableBackend();
      backend.notifyMember(_member, 'A', 'a');
      backend.notifyMember(_member, 'B', 'b');
      final hub = await _hub(backend);
      await _signIn(hub);
      await _until(() => hub.notifications.items.length == 2, 'the inbox');
      final target = hub.notifications.items.first;
      final marking = hub.notifications.markRead(target.id);
      expect(
        hub.notifications.unreadCount,
        1,
        reason: 'read before the server answers',
      );
      await marking;
      expect(backend.noteReads, [target.id]);
      expect(hub.notifications.unreadCount, 1);
    });

    test('puts a refused "read" back and says so', () async {
      final backend = FakeTableBackend();
      backend.notifyMember(_member, 'A', 'a');
      final hub = await _hub(backend);
      await _signIn(hub);
      await _until(() => hub.notifications.items.length == 1, 'the inbox');
      backend.failNext('/notifications/', status: 500, code: 'boom');
      await hub.notifications.markRead(hub.notifications.items.single.id);
      expect(
        hub.notifications.unreadCount,
        1,
        reason: 'the server refused: still unread',
      );
      expect(hub.notifications.actionError, isNotNull);
      expect(
        hub.notifications.actionError,
        isNot(contains('SECRET-SERVER-DETAIL')),
      );
      await hub.notifications.markRead(hub.notifications.items.single.id);
      expect(hub.notifications.actionError, isNull);
      expect(hub.notifications.unreadCount, 0);
    });

    test(
      '"read all" is the server\'s and a refusal puts everything back',
      () async {
        final backend = FakeTableBackend();
        for (final t in ['A', 'B', 'C']) {
          backend.notifyMember(_member, t, t.toLowerCase());
        }
        final hub = await _hub(backend);
        await _signIn(hub);
        await _until(() => hub.notifications.items.length == 3, 'the inbox');

        backend.failNext('/notifications/read-all', status: 500, code: 'boom');
        await hub.notifications.markAllRead();
        expect(hub.notifications.unreadCount, 3);
        expect(hub.notifications.actionError, isNotNull);

        await hub.notifications.markAllRead();
        expect(
          backend.readAllCalls,
          1,
          reason: 'only the second call reached the server',
        );
        expect(hub.notifications.unreadCount, 0);
        await hub.notifications.refresh();
        expect(hub.notifications.unreadCount, 0, reason: 'the server agrees');
      },
    );

    test(
      'sees a new notification after an order of the table changes, without asking',
      () async {
        final backend = FakeTableBackend();
        final hub = await _hub(backend, seat: true);
        await _signIn(hub);
        await _order(hub);
        await _until(
          () => hub.repository.liveStatus.value == LiveStatus.live,
          'the channel',
        );
        expect(hub.notifications.items, isEmpty);

        backend.notifyMember(
          _member,
          'Đang pha chế',
          'Đơn AIC-1001 đang được pha chế.',
        );
        backend.kitchenSets('Preparing');
        backend.channels.last.orderChanged();
        await _until(
          () => _titles(hub).contains('Đang pha chế'),
          'the inbox to follow the order',
        );
      },
    );

    test(
      'reads the points again when the inbox brings something new (a payment earns them after the sign-in)',
      () async {
        final backend = FakeTableBackend();
        final hub = await _hub(backend, seat: true);
        await _signIn(hub);
        await _order(hub);
        await _until(
          () => hub.repository.liveStatus.value == LiveStatus.live,
          'the channel',
        );
        final before = hub.context.identity!.points;

        backend.points = before + 8;
        backend.notifyMember(
          _member,
          'Đã thanh toán',
          'Đơn AIC-1001 đã được thanh toán.',
        );
        backend.channels.last.orderChanged();
        await _until(
          () => hub.context.identity!.points == before + 8,
          'the points to follow the payment',
        );
      },
    );

    test('reads the points again when the app comes back', () async {
      final backend = FakeTableBackend();
      final hub = await _hub(backend);
      await _signIn(hub);
      final before = hub.context.identity!.points;
      backend.points = before + 5;
      await hub.onResumed();
      await _until(
        () => hub.context.identity!.points == before + 5,
        'the points after resume',
      );
    });

    test(
      'keeps the inbox on screen when the customer service fails to answer',
      () async {
        final backend = FakeTableBackend();
        backend.notifyMember(_member, 'A', 'a');
        final hub = await _hub(backend);
        await _signIn(hub);
        await _until(() => hub.notifications.items.length == 1, 'the inbox');
        backend.customerServiceDown = true;
        await hub.notifications.refresh();
        expect(
          hub.notifications.items,
          hasLength(1),
          reason: 'a failed refresh changes nothing',
        );
        expect(hub.notifications.status, LoadStatus.ready);
      },
    );

    test(
      'a refused refresh token signs the member out and empties the inbox',
      () async {
        final backend = FakeTableBackend();
        backend.notifyMember(_member, 'A', 'a');
        final hub = await _hub(backend, seat: true);
        await _signIn(hub);
        await _until(() => hub.notifications.items.length == 1, 'the inbox');
        backend
          ..expireAccessTokens()
          ..refreshRefused = true;
        await hub.notifications.refresh();
        await pumpEventQueue();
        expect(hub.context.identity, isNull);
        expect(
          hub.notifications.items.where((n) => n.customerId != null),
          isEmpty,
        );
        expect(hub.context.session, isNotNull, reason: 'the table is kept');
      },
    );

    test('another account never sees the previous member\'s inbox', () async {
      final backend = FakeTableBackend();
      backend.notifyMember(_member, 'Riêng của thành viên 1', 'x');
      backend.notifyMember('khach2@aicos.test', 'Riêng của thành viên 2', 'y');
      final hub = await _hub(backend);
      await _signIn(hub);
      await _until(
        () => _titles(hub).contains('Riêng của thành viên 1'),
        'member 1 inbox',
      );
      hub.context.logout();
      await pumpEventQueue();
      expect(hub.notifications.items, isEmpty);

      await _signIn(hub, 'khach2@aicos.test', 'Matkhau-456');
      await _until(
        () => _titles(hub).contains('Riêng của thành viên 2'),
        'member 2 inbox',
      );
      expect(_titles(hub), ['Riêng của thành viên 2']);
    });

    test('opens the order only while it is in the table now', () async {
      final backend = FakeTableBackend();
      final hub = await _hub(backend, seat: true);
      await _signIn(hub);
      final order = await _order(hub);
      // The fake numbers its orders and its notifications alike: notification 1 is about the order of this table, notification 2 about another.
      backend.notifyMember(_member, 'Đơn của bàn này', 'x');
      backend.notifyMember(_member, 'Đơn cũ ở bàn khác', 'y');
      await hub.notifications.refresh();
      final here = hub.notifications.items.firstWhere(
        (n) => n.title == 'Đơn của bàn này',
      );
      final elsewhere = hub.notifications.items.firstWhere(
        (n) => n.title == 'Đơn cũ ở bàn khác',
      );
      final target = hub.notifications.resolve(here);
      expect(target.kind, NotificationTargetKind.order);
      expect(target.order!.id, order.id);
      final gone = hub.notifications.resolve(elsewhere);
      expect(
        gone.kind,
        NotificationTargetKind.history,
        reason:
            'a paid and closed table: the purchase history is where the order is',
      );
    });
  });

  test('Demo keeps its own notifications untouched', () async {
    final hub = newTestHub();
    addTearDown(hub.dispose);
    await hub.notifications.load();
    expect(hub.notifications.items, isNotEmpty);
    expect(hub.repository.capabilities.notifications, isTrue);
  });
}
