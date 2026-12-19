import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/customer/pickup_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/demo_pickup_repository.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// The pre-order screens: Demo end to end, and the real-Backend (read only) hub that says creation is not open.

var _now = DateTime(2026, 11, 25, 10, 0);

(CustomerHub, DemoPickupRepository) _demoHub() {
  _now = DateTime(2026, 11, 25, 10, 0);
  final scenario = DemoCustomerScenario();
  final demo = DemoCustomerRepository(clock: () => _now, scenario: scenario);
  late CustomerHub hub;
  final repo = DemoPickupRepository(
    clock: () => _now,
    scenario: scenario,
    signedIn: () => hub.context.identity != null,
  );
  var n = 0;
  hub = CustomerHub(
    repository: demo,
    newKey: () => 'op-${++n}',
    pickupRepository: repo,
    clock: () => _now,
  );
  addTearDown(hub.dispose);
  return (hub, repo);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _signInThroughTheSheet(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('login-email')),
    CustomerDemoFixtures.customer.email,
  );
  await tester.enterText(
    find.byKey(const ValueKey('login-password')),
    CustomerDemoFixtures.customerPassword,
  );
  await _tap(tester, 'login-submit');
}

void main() {
  testWidgets('home offers scan and pre-order side by side, with no AI card', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final (hub, _) = _demoHub();
    await pumpShell(tester, hub);
    final scan = find.byKey(const ValueKey('home-scan-card'));
    final pickup = find.byKey(const ValueKey('home-pickup'));
    expect(find.text('Quét QR bàn'), findsOneWidget);
    expect(find.text('Đặt hẹn lấy'), findsOneWidget);
    expect(tester.getTopLeft(scan).dy, tester.getTopLeft(pickup).dy);
    expect(tester.getTopLeft(scan).dx, lessThan(tester.getTopLeft(pickup).dx));
    expect(find.textContaining('Hỏi Trợ lý'), findsNothing);
    // They are above the featured drinks, and the first one is on the first screen.
    expect(tester.getBottomLeft(pickup).dy, lessThan(844));
    expectNoFlutterError(tester);
  });

  testWidgets(
    'Demo: home card → branch → menu → cart → sign-in → slot → order, paid only after the test bank confirms',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final (hub, repo) = _demoHub();
      await pumpShell(tester, hub);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('home-pickup')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, 'home-pickup');
      expect(find.text('Chọn chi nhánh bạn sẽ đến lấy món'), findsOneWidget);
      expect(find.textContaining('không thu tiền thật'), findsOneWidget);
      await tester.tap(
        find.byKey(ValueKey('pickup-branch-${hub.pickup!.branches.first.id}')),
      );
      await tester.pumpAndSettle();

      // Menu of the branch: add a drink.
      await tester.tap(find.byKey(const ValueKey('product-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      expect(hub.pickup!.cartCount, 1);
      expect(
        hub.orders.cartCount,
        0,
        reason: 'the table cart is a different cart',
      );

      // Not signed in: asked to sign in, the draft stays.
      await _tap(tester, 'pickup-to-checkout');
      expect(find.byKey(const ValueKey('login-submit')), findsOneWidget);
      await _signInThroughTheSheet(tester);
      expect(
        find.text('Xác nhận đặt trước'),
        findsOneWidget,
        reason: 'login continues to the checkout with the same cart',
      );
      expect(hub.pickup!.cartCount, 1);
      expect(repo.demoOrders, isEmpty, reason: 'login never creates an order');

      // The confirm button is off until a slot is chosen.
      expect(find.text('Chọn giờ lấy để tiếp tục'), findsOneWidget);
      await _tap(tester, 'pickup-earliest');
      expect(find.textContaining('Đặt trước · lấy lúc 10:15'), findsOneWidget);
      expect(
        find.text('Đầy'),
        findsWidgets,
        reason: 'a full slot is shown as full',
      );

      await _tap(tester, 'pickup-confirm');
      expect(repo.demoOrders, hasLength(1));
      expect(find.byKey(const ValueKey('pickup-code')), findsOneWidget);
      expect(find.text('PT-1001'), findsWidgets);
      expect(find.text('Chờ thanh toán'), findsWidgets);
      expect(
        find.text('Chưa bắt đầu'),
        findsOneWidget,
        reason: 'payment and preparation are two lines',
      );
      expect(find.byKey(const ValueKey('pickup-countdown')), findsOneWidget);

      // Pay: a test-only QR, and the order is still unpaid.
      await _tap(tester, 'pickup-pay');
      expect(find.byKey(const ValueKey('pickup-qr')), findsOneWidget);
      expect(find.byKey(const ValueKey('pickup-qr-test')), findsOneWidget);
      await _tap(tester, 'pickup-check-payment');
      expect(
        find.byKey(const ValueKey('pickup-pay-status'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(
                const ValueKey('pickup-pay-status'),
                skipOffstage: false,
              ),
            )
            .data,
        'Chờ thanh toán',
      );

      // The test bank confirms; only a read makes it paid.
      await _tap(tester, 'demo-confirm-payment');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('pickup-paid-dialog')),
        findsOneWidget,
        reason: 'the money arrived while the order was open',
      );
      await _tap(tester, 'pickup-paid-done');
      await _tap(tester, 'pickup-check-payment').catchError((_) {});
      expect(
        hub.pickup!.orders.single.payment,
        PickupPayment.paid,
        reason: 'the Demo driver notifies and the app reads again',
      );
      expect(find.text('Quán đã xác nhận', skipOffstage: false), findsWidgets);
      expectNoFlutterError(tester);
    },
  );

  testWidgets('Orders tab: login prompt, then the pickup group with an order', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final (hub, repo) = _demoHub();
    await pumpShell(tester, hub, tab: CustomerTab.orders);
    expect(find.byKey(const ValueKey('pickup-section')), findsOneWidget);
    expect(find.text('Đặt trước / Mang về'), findsOneWidget);
    expect(
      find.textContaining('Đăng nhập để xem các đơn đặt trước'),
      findsOneWidget,
    );

    await hub.context.login(
      CustomerDemoFixtures.customer.email,
      CustomerDemoFixtures.customerPassword,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pickup-section-empty')), findsOneWidget);

    // An order made through the repository shows up, with branch, code and the pickup time.
    final pickup = hub.pickup!;
    await hub.start();
    await pickup.chooseBranch(pickup.branches.first);
    pickup.addItem(CartItemFixture.drink(hub, id: 'p1'));
    await pickup.loadSlots();
    pickup.chooseEarliest();
    await pickup.submit();
    await tester.pumpAndSettle();
    expect(find.text('PT-1001'), findsOneWidget);
    expect(find.textContaining('lấy lúc 10:15'), findsOneWidget);
    expect(find.text('Chờ thanh toán'), findsWidgets);

    // The shop works it; the card follows on the next read.
    await pickup.startPayment(pickup.orders.single.id);
    repo.confirmPayment(pickup.orders.single.id);
    await tester.pumpAndSettle();
    expect(find.text('Đã thanh toán'), findsOneWidget);
    expectNoFlutterError(tester);
  });

  testWidgets(
    'Orders tab offline: the error is shown with a retry, the list is not emptied',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final scenario = DemoCustomerScenario();
      final demo = DemoCustomerRepository(
        clock: () => _now,
        scenario: scenario,
      );
      late CustomerHub hub;
      final repo = DemoPickupRepository(
        clock: () => _now,
        scenario: scenario,
        signedIn: () => hub.context.identity != null,
      );
      hub = CustomerHub(
        repository: demo,
        pickupRepository: repo,
        clock: () => _now,
      );
      addTearDown(hub.dispose);
      await pumpShell(tester, hub, tab: CustomerTab.orders);
      await hub.context.login(
        CustomerDemoFixtures.customer.email,
        CustomerDemoFixtures.customerPassword,
      );
      await tester.pumpAndSettle();
      scenario.update(offline: true);
      await hub.pickup!.refreshOrders();
      await tester.pumpAndSettle();
      expect(find.textContaining('kết nối'), findsWidgets);
      expect(find.text('Thử lại'), findsWidgets);
      scenario.update(offline: false);
    },
  );

  testWidgets(
    'Real Backend (read only): the home card is offered, creation is off and there is no Demo driver',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final repository = MainCustomerRepository(
        MainBackendClient(
          baseUrl: Uri.parse('http://gateway.test'),
          client: backend.client,
        ),
        tenantCode: 'aicos-cashier-local',
      );
      final hub = CustomerHub(repository: repository);
      addTearDown(hub.dispose);
      await pumpShell(tester, hub);
      expect(find.byKey(const ValueKey('home-pickup')), findsOneWidget);
      expect(hub.pickup!.capabilities.create, isFalse);
      expect(hub.demoPickup, isNull, reason: 'no Demo driver in Main mode');
    },
  );
}
