import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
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

Future<(CustomerHub, DemoCustomerRepository)> _ordered(
  WidgetTester tester,
) async {
  setViewport(tester, const Size(390, 844));
  final repo = newDemoRepository();
  final hub = newTestHub(repository: repo);
  await pumpShell(tester, hub, tab: CustomerTab.orders);
  await hub.context.scan('AICOS-DEMO-Q3-T05');
  hub.orders.addToCart(CartItemFixture.drink(hub));
  await hub.orders.submit();
  await tester.pumpAndSettle();
  return (hub, repo);
}

void main() {
  testWidgets('G5 Orders without a table explains and offers QR', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    await pumpShell(tester, newTestHub(), tab: CustomerTab.orders);
    expect(find.text('Bạn chưa chọn bàn'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Quét QR'));
    await tester.pumpAndSettle();
    expect(find.text('Quét QR bàn'), findsOneWidget);
  });

  testWidgets('G5 rounds, one bill, driver timeline and detail', (
    tester,
  ) async {
    final (hub, repo) = await _ordered(tester);
    expect(find.byKey(const ValueKey('bill-card')), findsOneWidget);
    expect(find.text('Đã nhận đơn'), findsWidgets);
    final id = hub.context.session!.id;
    // Demo driver (Bar) moves the order forward; the UI follows without reload.
    repo.advanceAllOrders(id);
    await tester.pumpAndSettle();
    expect(find.text('Đang pha chế'), findsWidgets);
    // second round → still one bill, total adds up
    hub.orders.addToCart(CartItemFixture.drink(hub, id: 'p2'));
    await hub.orders.submit();
    await tester.pumpAndSettle();
    expect(hub.orders.bill!.orders, hasLength(2));
    expect(find.byKey(const ValueKey('bill-card')), findsOneWidget);
    expect(find.text('2 lượt gọi món · Phiên đang mở'), findsOneWidget);
    await _tapKey(tester, 'order-${hub.orders.orders.last.id}');
    expect(find.text('Lượt gọi món 1', skipOffstage: false), findsNothing);
    expect(find.textContaining('Lượt gọi món 1 ·'), findsOneWidget);
    expect(find.textContaining('Đang pha chế ·'), findsOneWidget);
    expectNoFlutterError(tester);
  });

  testWidgets(
    'G5 no payment in the app: only a note to tell staff; the cashier settles',
    (tester) async {
      final (hub, repo) = await _ordered(tester);
      expect(find.byKey(const ValueKey('bill-pay')), findsNothing);
      expect(find.textContaining('Gọi nhân viên'), findsNothing);
      expect(find.text('Tiền mặt'), findsNothing);
      expect(find.textContaining('Chuyển khoản'), findsNothing);
      final note = find.byKey(const ValueKey('pay-note'));
      await tester.ensureVisible(note);
      expect(find.textContaining('báo nhân viên tại quán'), findsOneWidget);
      expect(find.byKey(const ValueKey('payment-paid')), findsNothing);
      // the simulated cashier settles at the counter → PAID, session NOT closed
      repo.settleAtCounter(hub.context.session!.id);
      await tester.pumpAndSettle();
      // paid orders leave "Đang xử lý" and are found under "Lịch sử"
      expect(find.byKey(const ValueKey('orders-all-paid')), findsOneWidget);
      expect(hub.context.session!.status, TableSessionStatus.paid);
      await tester.tap(find.text('Xem Lịch sử'));
      await tester.pumpAndSettle();
      expect(find.textContaining(hub.orders.orders.first.code), findsOneWidget);
      expect(repo.settleAtCounter(hub.context.session!.id), isNotNull);
    },
  );

  testWidgets(
    'G5 history tab: guests are asked to sign in, customers see past orders',
    (tester) async {
      final (hub, _) = await _ordered(tester);
      await _tapKey(tester, 'orders-segments');
      await tester.tap(find.text('Lịch sử'));
      await tester.pumpAndSettle();
      expect(find.text('Đăng nhập để xem lịch sử'), findsOneWidget);
      await hub.context.login('khach.demo@aicos.vn', 'Demo@123');
      await tester.pumpAndSettle();
      expect(find.textContaining('LS-0912'), findsOneWidget);
      await tester.tap(find.text('Đang xử lý'));
      await tester.pumpAndSettle();
      // A member is not the guest who ordered: the guest's table stays with the guest and the cashier.
      expect(hub.context.session, isNull);
      expect(find.text('Bạn chưa chọn bàn'), findsOneWidget);
    },
  );

  testWidgets('G5 offline shows stale notice with retry, not a blank page', (
    tester,
  ) async {
    final (hub, repo) = await _ordered(tester);
    repo.scenario.update(offline: true);
    await hub.orders.refresh();
    await tester.pumpAndSettle();
    expect(find.textContaining('dữ liệu gần nhất'), findsOneWidget);
    repo.scenario.update(offline: false);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.textContaining('dữ liệu gần nhất'), findsNothing);
  });

  testWidgets('G5 Demo panel drives orders and closing rules', (tester) async {
    final (hub, repo) = await _ordered(tester);
    await _tapKey(tester, 'open-demo-panel');
    await _tapKey(tester, 'demo-advance-all');
    expect(hub.orders.orders.single.status, GuestOrderStatus.preparing);
    await _tapKey(tester, 'demo-close-session');
    expect(find.textContaining('chưa thanh toán'), findsWidgets);
    expect(hub.context.session!.status, TableSessionStatus.open);
    await _tapKey(tester, 'demo-settle');
    expect(hub.orders.bill!.paid, isTrue);
    expect(repo.scenario.offline, isFalse);
    await _tapKey(tester, 'demo-offline');
    expect(repo.scenario.offline, isTrue);
  });
}
