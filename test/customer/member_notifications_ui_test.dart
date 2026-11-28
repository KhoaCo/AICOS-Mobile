import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// R6 screens against the fake Backend: the Notifications tab for a guest and for a signed-in member.

const _member = 'khach@aicos.test';

CustomerHub _hub(FakeTableBackend backend) {
  var n = 0;
  final hub = CustomerHub(
    repository: backend.repository(),
    newKey: () => 'op-nui-${++n}',
  );
  addTearDown(() => hub.repository.watchSession(null));
  return hub;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _signIn(WidgetTester tester, CustomerHub hub) async {
  await hub.context.login(_member, 'Matkhau-123');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'a guest sees the honest note and no promo filter (the real Backend has none)',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.notifications);
      expect(find.text('Thông báo chưa khả dụng'), findsNothing);
      expect(
        find.byKey(const ValueKey('notification-filter-order')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notification-filter-promo')),
        findsNothing,
      );
      expect(find.text('Ưu đãi'), findsNothing);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('notifications-guest-note')),
        findsOneWidget,
      );
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'a member sees the inbox of the server, reads one, reads all, and a refusal is shown',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      backend.notifyMember(
        _member,
        'Đang pha chế',
        'Đơn AIC-1001 đang được pha chế.',
        read: true,
      );
      backend.notifyMember(_member, 'Đã pha xong', 'Đơn AIC-1001 đã pha xong.');
      backend.notifyMember(
        _member,
        'Đã phục vụ',
        'Đơn AIC-1001 đã được phục vụ.',
      );
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.notifications);
      await _signIn(tester, hub);
      expect(find.text('Đã phục vụ'), findsOneWidget);
      expect(find.text('Đã pha xong'), findsOneWidget);
      expect(find.text('2 chưa đọc'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notifications-guest-note')),
        findsNothing,
      );

      backend.failNext('/notifications/read-all', status: 500, code: 'boom');
      await _tap(tester, 'notifications-read-all');
      expect(
        find.byKey(const ValueKey('notifications-action-error')),
        findsOneWidget,
      );
      expect(find.textContaining('SECRET-SERVER-DETAIL'), findsNothing);
      expect(
        find.text('2 chưa đọc'),
        findsOneWidget,
        reason: 'the server refused: nothing was read',
      );

      await _tap(tester, 'notifications-read-all');
      expect(find.text('Bạn đã đọc hết'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notifications-action-error')),
        findsNothing,
      );
      expect(backend.readAllCalls, 1);
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'each notification of an order that is no longer at the table opens its own detail',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      backend.notifyMember(
        _member,
        'Đã thanh toán',
        'Đơn AIC-7001 đã được thanh toán.',
        orderCode: 'AIC-7001',
      );
      backend.notifyMember(
        _member,
        'Hoàn tất',
        'Đơn AIC-7002 đã hoàn tất.',
        orderCode: 'AIC-7002',
      );
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.notifications);
      await _signIn(tester, hub);

      await tester.tap(find.text('Đã thanh toán'));
      await tester.pumpAndSettle();
      expect(find.text('Chi tiết thông báo'), findsOneWidget);
      expect(find.text('Đơn AIC-7001 đã được thanh toán.'), findsOneWidget);
      expect(find.textContaining('AIC-7002'), findsNothing);
      expect(find.textContaining('không còn hiệu lực'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hoàn tất'));
      await tester.pumpAndSettle();
      expect(find.text('Đơn AIC-7002 đã hoàn tất.'), findsOneWidget);
      expect(find.textContaining('AIC-7001'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey('notification-detail-history')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lịch sử đơn hàng'), findsOneWidget);
      expectNoFlutterError(tester);
    },
  );

  testWidgets('signing out empties the inbox on screen', (tester) async {
    setViewport(tester, const Size(390, 844));
    final backend = FakeTableBackend();
    backend.notifyMember(_member, 'Đã pha xong', 'Đơn AIC-1001 đã pha xong.');
    final hub = _hub(backend);
    await pumpShell(tester, hub, tab: CustomerTab.notifications);
    await _signIn(tester, hub);
    expect(find.text('Đã pha xong'), findsOneWidget);
    hub.context.logout();
    await tester.pumpAndSettle();
    expect(find.text('Đã pha xong'), findsNothing);
    expect(find.text('Chưa có thông báo'), findsOneWidget);
  });

  for (final (name, size) in customerViewports) {
    for (final scale in customerTextScales) {
      testWidgets('member inbox fits at $name, text x$scale', (tester) async {
        setViewport(tester, size, scale: scale);
        final backend = FakeTableBackend();
        for (final t in ['Đã nhận đơn', 'Đang pha chế', 'Đã pha xong']) {
          backend.notifyMember(
            _member,
            t,
            'Đơn AIC-1001 — một dòng nội dung đủ dài để kiểm tra xuống dòng ở màn hình hẹp và chữ lớn.',
          );
        }
        final hub = _hub(backend);
        await pumpShell(tester, hub, tab: CustomerTab.notifications);
        await _signIn(tester, hub);
        expect(find.text('Đã pha xong'), findsOneWidget);
        expectNoFlutterError(tester);
      });
    }
  }
}
