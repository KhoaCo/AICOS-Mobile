import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/customer/pickup_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/demo_pickup_repository.dart';
import 'package:aicos_mobile/repositories/customer/main_pickup_repository.dart';
import 'package:aicos_mobile/screens/customer/pickup/pickup_order_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'customer_test_support.dart';

// What the QR of a pickup payment carries. A banking app rejects a web link as "invalid QR" (seen on a real phone with Vietcombank and
// Shinhan), so the QR must be the VietQR payload the Payment service sends as `bankQrPayload`, and the checkout link must never be drawn.

const _bankQr =
    '00020101021238570010A000000727012700069704220113VQRQAOAZY47780208QRIBFTTA53037045405120005802VN62120808AICOS64626304AE50';
const _checkout = 'https://pay.payos.vn/web/437f5f05f8294ffcaebc8e6c2ed2c419';

Map<String, dynamic> _transaction({
  String method = 'PayOS',
  String? bankQr,
  String? checkoutUrl = _checkout,
}) => {
  'id': 'pay-1',
  'orderId': 'order-1',
  'amount': 12000,
  'method': method,
  'status': 'Pending',
  'checkoutUrl': checkoutUrl,
  'expiresAtUtc': '2026-12-01T08:08:44Z',
  'bankQrPayload': ?bankQr,
  if (bankQr != null) 'bankQrFormat': 'VietQR-EMV',
};

class _Repo extends DemoPickupRepository {
  _Repo({
    required super.clock,
    required super.scenario,
    required super.signedIn,
    required this.shape,
  });
  final PickupPaymentAttempt Function(PickupPaymentAttempt demo) shape;
  var verifies = 0;

  @override
  Future<PickupPaymentAttempt?> verifyPayment(String orderId) {
    verifies++;
    return super.verifyPayment(orderId);
  }

  @override
  Future<PickupPaymentAttempt> startPayment(String orderId) async =>
      shape(await super.startPayment(orderId));
}

void main() {
  group('the payment mapper', () {
    test(
      'a real attempt draws the bank (VietQR) payload, not the checkout page',
      () {
        final a = MainPickupMappers.attempt(
          _transaction(bankQr: _bankQr),
          'PayOS',
        );
        expect(a.qrContent, _bankQr);
        expect(a.paymentUrl, _checkout);
        expect(a.testOnly, isFalse);
      },
    );

    test(
      'without a bank payload the QR is empty: a web link is never a QR',
      () {
        final a = MainPickupMappers.attempt(_transaction(), 'PayOS');
        expect(a.qrContent, isNull);
        expect(a.paymentUrl, _checkout);
        expect(
          MainPickupMappers.attempt(
            _transaction(bankQr: ''),
            'PayOS',
          ).qrContent,
          isNull,
        );
      },
    );

    test('the Mock provider keeps its own test-only code', () {
      final a = MainPickupMappers.attempt(
        _transaction(method: 'Mock'),
        'PayOS',
      );
      expect(a.testOnly, isTrue);
      expect(a.qrContent, _checkout);
    });
  });

  group('the order screen', () {
    var now = DateTime(2026, 11, 25, 10, 0);

    Future<(CustomerHub, String)> placedOrder(
      PickupPaymentAttempt Function(PickupPaymentAttempt demo) shape,
    ) async {
      final scenario = DemoCustomerScenario();
      late CustomerHub hub;
      final repo = _Repo(
        clock: () => now,
        scenario: scenario,
        signedIn: () => hub.context.identity != null,
        shape: shape,
      );
      var n = 0;
      hub = CustomerHub(
        repository: DemoCustomerRepository(
          clock: () => now,
          scenario: scenario,
        ),
        newKey: () => 'op-${++n}',
        pickupRepository: repo,
        clock: () => now,
      );
      addTearDown(hub.dispose);
      await hub.start();
      await hub.context.login(
        CustomerDemoFixtures.customer.email,
        CustomerDemoFixtures.customerPassword,
      );
      final p = hub.pickup!;
      await p.chooseBranch(p.branches.first);
      p.addItem(CartItemFixture.drink(hub, id: 'p1'));
      await p.loadSlots();
      p.chooseEarliest();
      await p.submit();
      return (hub, p.placed!.id);
    }

    Future<void> open(WidgetTester tester, CustomerHub hub, String id) async {
      setViewport(tester, const Size(390, 1200));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PickupOrderScreen(hub: hub, orderId: id, justPlaced: true),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pickup-pay')));
      await tester.pumpAndSettle();
    }

    testWidgets('a bank payload is drawn as the QR, with no link card', (
      tester,
    ) async {
      final (hub, id) = await placedOrder(
        (demo) => PickupPaymentAttempt(
          orderId: demo.orderId,
          state: PickupAttemptState.pending,
          amount: demo.amount,
          qrContent: _bankQr,
          paymentUrl: _checkout,
          expiresAt: demo.expiresAt,
        ),
      );
      await open(tester, hub, id);
      expect(find.byKey(const ValueKey('pickup-qr')), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.byKey(const ValueKey('pickup-pay-link')), findsNothing);
    });

    testWidgets(
      'no bank payload: no QR at all, a link to open or copy instead',
      (tester) async {
        final (hub, id) = await placedOrder(
          (demo) => PickupPaymentAttempt(
            orderId: demo.orderId,
            state: PickupAttemptState.pending,
            amount: demo.amount,
            paymentUrl: _checkout,
            expiresAt: demo.expiresAt,
          ),
        );
        final copied = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied.add((call.arguments as Map)['text'] as String);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await open(tester, hub, id);
        expect(find.byKey(const ValueKey('pickup-qr')), findsNothing);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.byKey(const ValueKey('pickup-pay-link')), findsOneWidget);
        expect(find.text(_checkout), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('pickup-copy-link')));
        await tester.pumpAndSettle();
        expect(copied, [_checkout]);
      },
    );
  });
  group('the order screen while a payment is pending', () {
    // The screen asks the server on its own every few seconds (the webhook may be late), and only while there is something to wait for.
    var now = DateTime(2026, 11, 25, 10, 0);

    Future<(_Repo, CustomerHub, String)> place() async {
      final scenario = DemoCustomerScenario();
      late CustomerHub hub;
      final repo = _Repo(
        clock: () => now,
        scenario: scenario,
        signedIn: () => hub.context.identity != null,
        shape: (demo) => demo,
      );
      var n = 0;
      hub = CustomerHub(
        repository: DemoCustomerRepository(
          clock: () => now,
          scenario: scenario,
        ),
        newKey: () => 'op-${++n}',
        pickupRepository: repo,
        clock: () => now,
      );
      addTearDown(hub.dispose);
      await hub.start();
      await hub.context.login(
        CustomerDemoFixtures.customer.email,
        CustomerDemoFixtures.customerPassword,
      );
      final p = hub.pickup!;
      await p.chooseBranch(p.branches.first);
      p.addItem(CartItemFixture.drink(hub, id: 'p1'));
      await p.loadSlots();
      p.chooseEarliest();
      await p.submit();
      return (repo, hub, p.placed!.id);
    }

    Future<void> show(WidgetTester tester, CustomerHub hub, String id) async {
      setViewport(tester, const Size(390, 1200));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PickupOrderScreen(hub: hub, orderId: id, justPlaced: true),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a pending attempt is asked again every few seconds', (
      tester,
    ) async {
      final (repo, hub, id) = await place();
      await show(tester, hub, id);
      await tester.tap(find.byKey(const ValueKey('pickup-pay')));
      await tester.pumpAndSettle();
      final before = repo.verifies;
      await tester.pump(const Duration(seconds: 13));
      expect(
        repo.verifies,
        greaterThanOrEqualTo(before + 2),
        reason: 'two polls fit in 13 seconds at one every 6',
      );
    });

    testWidgets('with no payment started the screen does not keep asking', (
      tester,
    ) async {
      final (repo, hub, id) = await place();
      await show(tester, hub, id);
      final before = repo.verifies;
      await tester.pump(const Duration(seconds: 20));
      expect(repo.verifies, before);
    });
  });
  group('the success message', () {
    var now = DateTime(2026, 11, 25, 10, 0);

    Future<(_Repo, CustomerHub, String)> place() async {
      final scenario = DemoCustomerScenario();
      late CustomerHub hub;
      final repo = _Repo(
        clock: () => now,
        scenario: scenario,
        signedIn: () => hub.context.identity != null,
        shape: (demo) => demo,
      );
      var n = 0;
      hub = CustomerHub(
        repository: DemoCustomerRepository(
          clock: () => now,
          scenario: scenario,
        ),
        newKey: () => 'op-${++n}',
        pickupRepository: repo,
        clock: () => now,
      );
      addTearDown(hub.dispose);
      await hub.start();
      await hub.context.login(
        CustomerDemoFixtures.customer.email,
        CustomerDemoFixtures.customerPassword,
      );
      final p = hub.pickup!;
      await p.chooseBranch(p.branches.first);
      p.addItem(CartItemFixture.drink(hub, id: 'p1'));
      await p.loadSlots();
      p.chooseEarliest();
      await p.submit();
      return (repo, hub, p.placed!.id);
    }

    Future<void> show(WidgetTester tester, CustomerHub hub, String id) async {
      setViewport(tester, const Size(390, 1200));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PickupOrderScreen(hub: hub, orderId: id, justPlaced: true),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'money arriving while the order is open shows the dialog once, then the banner stays',
      (tester) async {
        final (repo, hub, id) = await place();
        await show(tester, hub, id);
        expect(find.byKey(const ValueKey('pickup-paid-banner')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('pickup-pay')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('demo-confirm-payment')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('demo-confirm-payment')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pickup-paid-dialog')),
          findsOneWidget,
        );
        expect(find.text('Thanh toán thành công'), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('pickup-paid-done')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('pickup-paid-dialog')), findsNothing);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('pickup-paid-banner')),
          -300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const ValueKey('pickup-paid-banner')),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 20));
        expect(
          find.byKey(const ValueKey('pickup-paid-dialog')),
          findsNothing,
          reason: 'it is shown once, not on every refresh',
        );
        expect(repo.verifies, greaterThan(0));
      },
    );

    testWidgets(
      'an order already paid when opened shows the banner but no dialog',
      (tester) async {
        final (repo, hub, id) = await place();
        await repo.startPayment(id);
        repo.confirmPayment(id);
        await hub.pickup!.refreshOrder(id);
        await show(tester, hub, id);
        expect(
          find.byKey(const ValueKey('pickup-paid-banner')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('pickup-paid-dialog')), findsNothing);
      },
    );

    testWidgets('an unpaid order shows no success message', (tester) async {
      final (_, hub, id) = await place();
      await show(tester, hub, id);
      expect(find.byKey(const ValueKey('pickup-paid-banner')), findsNothing);
      expect(find.byKey(const ValueKey('pickup-paid-dialog')), findsNothing);
    });
  });
}
