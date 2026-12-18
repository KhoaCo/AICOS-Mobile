import 'package:aicos_mobile/controllers/customer/customer_order_controller.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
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

Future<void> _scrollHome(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find
        .descendant(
          of: find.byKey(const PageStorageKey('customer-home')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('G2 Home shows branch, banners, featured, offers and utilities', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    await pumpShell(tester, newTestHub());
    expect(find.text('Xin chào, Khách'), findsOneWidget);
    expect(find.text('DEMO'), findsWidgets);
    expect(find.text('Hồ Con Rùa (Q.3)'), findsOneWidget);
    expect(find.text('Tại bàn'), findsOneWidget);
    expect(find.text('Quét QR để gọi món'), findsOneWidget);
    // The round chat button is the one way in to the assistant; the home page has no card for it any more.
    expect(find.text('Hỏi Trợ lý AICOS (AI)'), findsNothing);
    expect(find.byKey(const ValueKey('ai-chat-fab')), findsOneWidget);
    await _scrollHome(tester, find.text('Món nổi bật'));
    expect(find.text('Món nổi bật'), findsOneWidget);
    expect(find.text('Phin Sữa Đá Đậm Vị'), findsWidgets);
    await _scrollHome(tester, find.text('Tiện ích'));
    expect(find.text('Hỗ trợ'), findsOneWidget);
    expectNoFlutterError(tester);
  });

  testWidgets('G2 branch picker switches branch when nothing is in progress', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final hub = newTestHub();
    await pumpShell(tester, hub);
    await _tapKey(tester, 'branch-chip');
    await _tapKey(tester, 'branch-q1');
    expect(hub.context.branch?.id, 'q1');
    expect(find.text('Nguyễn Huệ (Q.1)'), findsOneWidget);
  });

  testWidgets('G2 branch change is refused with a cart and explains why', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final hub = newTestHub();
    await pumpShell(tester, hub);
    await hub.context.scan('AICOS-DEMO-Q3-T05');
    hub.orders.addToCart(CartItemFixture.drink(hub));
    await tester.pumpAndSettle();
    await _tapKey(tester, 'branch-chip');
    await _tapKey(tester, 'branch-pn');
    expect(find.text('Chưa thể đổi chi nhánh'), findsOneWidget);
    expect(hub.context.branch?.id, 'q3');
    expect(hub.orders.cart, hasLength(1));
  });

  testWidgets(
    'G2 menu search ignores accents, filters categories, shows empty',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      await pumpShell(tester, newTestHub(), tab: CustomerTab.menu);
      expect(find.byKey(const ValueKey('product-p4')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('menu-search')),
        'tra dao',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('product-p4')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-p1')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('menu-search')),
        'khong co mon nay',
      );
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy món'), findsOneWidget);
      await tester.tap(find.text('Xóa bộ lọc'));
      await tester.pumpAndSettle();
      await _tapKey(tester, 'category-freeze');
      expect(find.byKey(const ValueKey('product-p5')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-p1')), findsNothing);
    },
  );

  testWidgets('G2 unavailable product shows a text badge and cannot be added', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    await pumpShell(tester, newTestHub(), tab: CustomerTab.menu);
    await _tapKey(tester, 'category-other');
    expect(find.text('Tạm hết'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('product-p8')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Thêm vào giỏ'), findsNothing);
  });

  testWidgets('G2 support sheet is information only and sends nothing', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    await pumpShell(tester, newTestHub());
    await _scrollHome(tester, find.text('Hỗ trợ'));
    await tester.tap(find.text('Hỗ trợ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('không gửi tin nhắn'), findsOneWidget);
    expect(find.text('1900 8888'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets(
    'G2/G3 add before scan only remembers the choice; scan returns to the drink; confirm adds once; submit once',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final repo = newDemoRepository();
      final hub = newTestHub(repository: repo);
      await pumpShell(tester, hub, tab: CustomerTab.menu);
      // customise before scanning: size M costs 6.000đ more
      await _tapKey(tester, 'product-p1');
      expect(find.text('Thêm vào giỏ'), findsOneWidget);
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      expect(find.text('Quét QR tại bàn để đặt món'), findsOneWidget);
      expect(hub.orders.cart, isEmpty);
      expect(hub.orders.pendingSelection?.product.id, 'p1');
      await tester.tap(find.widgetWithText(FilledButton, 'Quét QR'));
      await tester.pumpAndSettle();
      // scan a valid fixture
      await _tapKey(tester, 'qr-AICOS-DEMO-Q3-T05');
      // back on the same drink, same choice, nothing added yet
      expect(hub.context.session?.tableCode, 'T05');
      expect(hub.orders.cart, isEmpty);
      expect(find.text('Thêm vào giỏ'), findsOneWidget);
      expect(find.text('Lưu thay đổi'), findsNothing);
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      expect(hub.orders.cart, hasLength(1));
      expect(hub.orders.pendingSelection, isNull);
      expect(find.byKey(const ValueKey('cart-bar')), findsOneWidget);
      // open the cart and submit
      await _tapKey(tester, 'cart-bar');
      await _tapKey(tester, 'cart-inc-line-1');
      expect(hub.orders.cart.single.quantity, 2);
      await _tapKey(tester, 'cart-submit');
      expect(hub.orders.orders, hasLength(1));
      expect(hub.orders.cart, isEmpty);
      expect(find.byKey(const ValueKey('order-success-title')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('cart-submit')),
        findsNothing,
        reason: 'cart sheet closed',
      );
      expect(find.textContaining('báo nhân viên'), findsOneWidget);
      expect((await repo.bill(hub.context.session!.id)).orders, hasLength(1));
      expectNoFlutterError(tester);
    },
  );

  testWidgets('G3 an invalid QR shows an error and keeps the current table', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final hub = newTestHub();
    await pumpShell(tester, hub, tab: CustomerTab.scan);
    await _tapKey(tester, 'qr-AICOS-DEMO-Q3-T05');
    expect(hub.context.session?.tableCode, 'T05');
    await tapTab(
      tester,
      CustomerTab.scan,
    ); // a valid scan takes the guest to the menu
    await _tapKey(tester, 'qr-AICOS-DEMO-EXPIRED');
    expect(find.byKey(const ValueKey('scan-error')), findsOneWidget);
    expect(find.textContaining('hết hạn'), findsWidgets);
    expect(hub.context.session?.tableCode, 'T05');
    await tester.enterText(find.byKey(const ValueKey('scan-code')), 'abc');
    await _tapKey(tester, 'scan-submit');
    expect(find.textContaining('không bị thay đổi'), findsOneWidget);
  });

  testWidgets(
    'G3 scanning another table asks first and offers no silent switch',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub, tab: CustomerTab.scan);
      await _tapKey(tester, 'qr-AICOS-DEMO-Q3-T05');
      await tapTab(
        tester,
        CustomerTab.scan,
      ); // a valid scan takes the guest to the menu
      await _tapKey(tester, 'qr-AICOS-DEMO-Q3-T14');
      expect(find.textContaining('Chuyển sang bàn T14'), findsOneWidget);
      await tester.tap(find.text('Giữ bàn hiện tại'));
      await tester.pumpAndSettle();
      expect(hub.context.session?.tableCode, 'T05');
      await _tapKey(tester, 'qr-AICOS-DEMO-Q3-T14');
      await _tapKey(tester, 'scan-confirm-switch');
      expect(hub.context.session?.tableCode, 'T14');
    },
  );

  testWidgets(
    'G3 lost ACK in the UI shows UNKNOWN and recovers without a duplicate',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final repo = newDemoRepository();
      final hub = newTestHub(repository: repo);
      await pumpShell(tester, hub, tab: CustomerTab.menu);
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      hub.orders.addToCart(CartItemFixture.drink(hub));
      await tester.pumpAndSettle();
      repo.scenario.update(nextSubmit: DemoFault.lostAck);
      await _tapKey(tester, 'cart-bar');
      await _tapKey(tester, 'cart-submit');
      expect(hub.orders.submitState, SubmitState.unknown);
      expect(find.text('Kiểm tra và gửi lại'), findsOneWidget);
      await _tapKey(tester, 'cart-submit');
      expect(hub.orders.orders, hasLength(1));
      expect((await repo.bill(hub.context.session!.id)).orders, hasLength(1));
    },
  );
}
