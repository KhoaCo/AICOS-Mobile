import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _login(WidgetTester tester) async {
  await _tapKey(tester, 'profile-login');
  await _tapKey(tester, 'login-fill-demo');
  await _tapKey(tester, 'login-submit');
}

void main() {
  group('G6 notifications', () {
    testWidgets('badge, read one, read all, filters', (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      expect(hub.notifications.unreadCount, 2);
      // The bell on the home page carries the badge; it opens the notifications.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-bell')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('home-bell')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('notification-promo-welcome')),
      );
      await tester.pumpAndSettle();
      // a public promo leads to the menu and is now read
      expect(hub.notifications.unreadCount, 1);
      await tapTab(tester, CustomerTab.notifications);
      await _tapKey(tester, 'notification-filter-order');
      expect(find.text('Chưa có thông báo'), findsOneWidget);
      await _tapKey(tester, 'notification-filter-all');
      await _tapKey(tester, 'notifications-read-all');
      expect(hub.notifications.unreadCount, 0);
      expect(find.byKey(const ValueKey('unread-promo-seasonal')), findsNothing);
    });

    testWidgets('order events arrive live, deep link opens the order', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final repo = newDemoRepository();
      final hub = newTestHub(repository: repo);
      await pumpShell(tester, hub, tab: CustomerTab.notifications);
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      hub.orders.addToCart(CartItemFixture.drink(hub));
      await hub.orders.submit();
      await tester.pumpAndSettle();
      expect(find.textContaining('đã được ghi nhận'), findsOneWidget);
      repo.advanceAllOrders(hub.context.session!.id);
      await tester.pumpAndSettle();
      expect(find.textContaining('đang được pha chế'), findsOneWidget);
      // duplicate event: still one tile
      repo.replayLastEvent();
      await tester.pumpAndSettle();
      expect(find.textContaining('đang được pha chế'), findsOneWidget);
      await tester.tap(find.textContaining('đang được pha chế'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Lượt gọi món 1'), findsOneWidget);
    });

    testWidgets('a notification of a closed session ends on a safe screen', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final repo = newDemoRepository();
      final hub = newTestHub(repository: repo);
      await pumpShell(tester, hub, tab: CustomerTab.notifications);
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      hub.orders.addToCart(CartItemFixture.drink(hub));
      await hub.orders.submit();
      final id = hub.context.session!.id;
      await hub.orders.requestPayment(PaymentMethod.cash);
      repo.confirmCash(id);
      for (var i = 0; i < 3; i++) {
        repo.advanceAllOrders(id);
      }
      repo.closeSession(id);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('đã được ghi nhận'));
      await tester.pumpAndSettle();
      expect(find.text('Thông báo không còn hiệu lực'), findsOneWidget);
      expect(find.textContaining('Phiên bàn đã đóng'), findsOneWidget);
      await tester.tap(find.text('Xem đơn hàng'));
      await tester.pumpAndSettle();
      expect(find.text('Đơn hàng'), findsWidgets);
      expectNoFlutterError(tester);
    });

    testWidgets('personal promos appear after login and vanish after logout', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub, tab: CustomerTab.profile);
      final before = hub.notifications.visible.length;
      await _login(tester);
      expect(hub.notifications.visible.length, before + 1);
      await _tapKey(tester, 'logout');
      await tester.tap(find.byKey(const ValueKey('logout-yes')));
      await tester.pumpAndSettle();
      expect(hub.notifications.visible.length, before);
    });
  });

  group('G7 customer', () {
    testWidgets('guest has no personal data; wrong login shows an error', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub, tab: CustomerTab.profile);
      expect(find.text('Khách chưa đăng nhập'), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-vouchers')), findsNothing);
      await _tapKey(tester, 'profile-login');
      await _tapKey(tester, 'login-submit');
      expect(find.text('Nhập email.'), findsOneWidget);
      expect(find.text('Nhập mật khẩu.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('login-email')),
        'a@b.c',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password')),
        'sai',
      );
      await _tapKey(tester, 'login-submit');
      expect(find.byKey(const ValueKey('login-error')), findsOneWidget);
      expect(hub.context.isCustomer, isFalse);
    });

    testWidgets(
      "login leaves the guest's table and cart, shows vouchers/history/Demo suggestions",
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final repo = newDemoRepository();
        final hub = newTestHub(repository: repo);
        await pumpShell(tester, hub, tab: CustomerTab.profile);
        await hub.context.scan('AICOS-DEMO-Q3-T05');
        hub.orders.addToCart(CartItemFixture.drink(hub));
        await tester.pumpAndSettle();
        final sessionId = hub.context.session!.id;
        await _login(tester);
        expect(hub.context.isCustomer, isTrue);
        expect(
          hub.context.session,
          isNull,
          reason: "the table was the guest's",
        );
        expect(hub.orders.cart, isEmpty, reason: "the cart was the guest's");
        expect(
          (await repo.bill(sessionId)).orders,
          isEmpty,
          reason: 'login creates no order',
        );
        expect(
          find.byKey(const ValueKey('profile-display-name')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('birthday-card')), findsOneWidget);
        expect(find.byKey(const ValueKey('suggestions-note')), findsOneWidget);
        expect(
          find.textContaining('không phải gợi ý của AI thật'),
          findsOneWidget,
        );
        await _tapKey(tester, 'profile-vouchers');
        expect(
          find.byKey(const ValueKey('voucher-v-birthday')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('voucher-v-birthday')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('không tự áp dụng giảm giá'),
          findsOneWidget,
        );
        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await _tapKey(tester, 'profile-history');
        expect(find.textContaining('LS-0912'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        // the member scans the table themself, then orders from their own cart: exactly one order
        await hub.context.scan('AICOS-DEMO-Q3-T05');
        await tester.pumpAndSettle();
        hub.orders.addToCart(CartItemFixture.drink(hub));
        await hub.orders.submit();
        expect(hub.orders.orders, hasLength(1));
      },
    );

    testWidgets(
      'edit profile and logout clears personal data and leaves the table',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final hub = newTestHub();
        await pumpShell(tester, hub, tab: CustomerTab.profile);
        await hub.context.scan('AICOS-DEMO-Q3-T05');
        await _login(tester);
        await _tapKey(tester, 'profile-edit');
        await tester.enterText(
          find.byKey(const ValueKey('profile-name')),
          'Trần Bảo Ngọc',
        );
        await _tapKey(tester, 'profile-save');
        expect(find.text('Trần Bảo Ngọc'), findsOneWidget);
        await _tapKey(tester, 'logout');
        await tester.tap(find.byKey(const ValueKey('logout-yes')));
        await tester.pumpAndSettle();
        expect(hub.context.isCustomer, isFalse);
        expect(hub.account.vouchers, isEmpty);
        expect(hub.account.history, isEmpty);
        expect(hub.context.session, isNull, reason: 'a guest again');
        expect(find.text('Trần Bảo Ngọc'), findsNothing);
      },
    );

    testWidgets(
      'login sheet stays usable with the keyboard open on a small phone',
      (tester) async {
        setViewport(tester, const Size(320, 568), scale: 1.3);
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        addTearDown(tester.view.resetViewInsets);
        final hub = newTestHub();
        await pumpShell(tester, hub, tab: CustomerTab.profile);
        await _tapKey(tester, 'profile-login');
        await tester.ensureVisible(find.byKey(const ValueKey('login-submit')));
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byKey(const ValueKey('login-submit')));
        expect(rect.bottom, lessThanOrEqualTo(568 - 260 + 1));
        expectNoFlutterError(tester);
      },
    );
  });
}
