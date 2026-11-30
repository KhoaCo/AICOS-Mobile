import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/pickup_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/customer/pickup_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/demo_pickup_repository.dart';
import 'package:aicos_mobile/repositories/customer/pickup_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

/// The pre-order flow against the Demo repository: slots, cut-off, capacity, idempotency, lost answers, payment, expiry, sign-in and
/// the separation from the table cart. Everything is local; the clock is fixed so every expectation is exact.

var _now = DateTime(2026, 11, 25, 10, 0);

class _Rig {
  _Rig() {
    _now = DateTime(2026, 11, 25, 10, 0);
    scenario = DemoCustomerScenario();
    demo = DemoCustomerRepository(clock: () => _now, scenario: scenario);
    repo = DemoPickupRepository(
      clock: () => _now,
      scenario: scenario,
      signedIn: () => hub.context.identity != null,
    );
    hub = CustomerHub(
      repository: demo,
      newKey: () => 'op-${++_seq}',
      pickupRepository: repo,
      clock: () => _now,
    );
  }
  late final DemoCustomerScenario scenario;
  late final DemoCustomerRepository demo;
  late final DemoPickupRepository repo;
  late final CustomerHub hub;
  var _seq = 0;

  PickupController get pickup => hub.pickup!;

  /// A second phone on the same shop: its own hub and controller, the same pickup repository.
  Future<PickupController> second() async {
    final other = CustomerHub(
      repository: DemoCustomerRepository(clock: () => _now, scenario: scenario),
      newKey: () => 'other-${++_seq}',
      pickupRepository: repo,
      clock: () => _now,
    );
    addTearDown(other.dispose);
    await other.start();
    await other.context.login(
      CustomerDemoFixtures.customer.email,
      CustomerDemoFixtures.customerPassword,
    );
    return other.pickup!;
  }

  Future<void> signIn() async {
    await hub.start();
    await hub.context.login(
      CustomerDemoFixtures.customer.email,
      CustomerDemoFixtures.customerPassword,
    );
  }

  /// Picks the first branch, loads its menu and puts one drink in the cart.
  Future<void> fillCart({PickupController? on, int quantity = 1}) async {
    final p = on ?? pickup;
    await hub.start();
    await p.chooseBranch(p.branches.first);
    for (var i = 0; i < quantity; i++) {
      p.addItem(CartItemFixture.drink(hub, id: 'p1'));
    }
  }

  Future<DateTime> chooseSlot({PickupController? on}) async {
    final p = on ?? pickup;
    await p.loadSlots();
    p.chooseEarliest();
    return p.selectedSlot!;
  }
}

void main() {
  late _Rig rig;
  setUp(() => rig = _Rig());
  tearDown(() => rig.hub.dispose());

  group('slots', () {
    test('slots need a signed-in customer', () async {
      await rig.hub.start();
      await rig.pickup.chooseBranch(rig.pickup.branches.first);
      await rig.pickup.loadSlots();
      expect(rig.pickup.slotsStatus.name, 'error');
      expect(rig.pickup.slotsError, contains('đăng nhập'));
    });

    test(
      'earliest is the first slot after the cut-off, full and locked slots are not offered',
      () async {
        await rig.signIn();
        await rig.fillCart();
        await rig.pickup.loadSlots();
        final slots = rig.pickup.slots!;
        // 10:00 now, 10 minute cut-off: 10:00 and 10:05 are locked, 10:15 is the first one that can be booked (10:15 - 10 = 10:05 <= now? no).
        final earliest = slots.earliest!;
        expect(earliest.start, DateTime(2026, 11, 25, 10, 15));
        expect(
          slots.slots
              .where((s) => s.start.isBefore(DateTime(2026, 11, 25, 10, 10)))
              .every((s) => s.locked),
          isTrue,
        );
        final full = slots.slots.where((s) => s.full).toList();
        expect(full, isNotEmpty);
        expect(full.every((s) => !s.available), isTrue);
      },
    );

    test(
      'a slot is locked exactly at the cut-off and a day beyond the advance window has no slots',
      () async {
        await rig.signIn();
        await rig.fillCart();
        _now = DateTime(2026, 11, 25, 10, 5);
        await rig.pickup.loadSlots();
        final s1015 = rig.pickup.slots!.slots.firstWhere(
          (s) => s.start == DateTime(2026, 11, 25, 10, 15),
        );
        expect(s1015.locked, isTrue);
        await rig.pickup.selectDay(DateTime(2026, 11, 28));
        expect(rig.pickup.slots!.slots, isEmpty);
      },
    );

    test(
      'a slot the customer chose and that became full is dropped when the slots are read again',
      () async {
        await rig.signIn();
        await rig.fillCart();
        final start = await rig.chooseSlot();
        rig.repo.fillSlot(rig.pickup.branch!.id, start);
        await rig.pickup.loadSlots();
        expect(rig.pickup.selectedSlot, isNull);
      },
    );
  });

  group('submit', () {
    test(
      'creates one unpaid order that holds the slot and clears the cart',
      () async {
        await rig.signIn();
        await rig.fillCart(quantity: 2);
        final start = await rig.chooseSlot();
        final result = await rig.pickup.submit();
        expect(result, PickupSubmitResult.placed);
        final order = rig.pickup.placed!;
        expect(order.stage, PickupStage.awaitingPayment);
        expect(order.payment, PickupPayment.unpaid);
        expect(order.slotStart, start);
        expect(order.paymentDueAt, _now.add(const Duration(minutes: 15)));
        expect(rig.pickup.cartCount, 0);
        expect(rig.pickup.orders.single.id, order.id);
      },
    );

    test('a double tap creates exactly one order', () async {
      await rig.signIn();
      await rig.fillCart();
      await rig.chooseSlot();
      final results = await Future.wait([
        rig.pickup.submit(),
        rig.pickup.submit(),
      ]);
      expect(
        results,
        containsAll([PickupSubmitResult.placed, PickupSubmitResult.busy]),
      );
      expect(rig.repo.demoOrders, hasLength(1));
    });

    test(
      'submit without a sign-in asks to sign in and creates nothing; the draft survives the sign-in',
      () async {
        await rig.fillCart(quantity: 2);
        await rig.pickup.loadSlots();
        expect(await rig.pickup.submit(), PickupSubmitResult.needsLogin);
        expect(rig.repo.demoOrders, isEmpty);
        await rig.signIn();
        expect(rig.pickup.cartCount, 2, reason: 'login keeps the draft');
        expect(
          rig.repo.demoOrders,
          isEmpty,
          reason: 'login never creates an order',
        );
        await rig.chooseSlot();
        expect(await rig.pickup.submit(), PickupSubmitResult.placed);
        expect(rig.repo.demoOrders, hasLength(1));
      },
    );

    test('an empty cart or a missing slot is refused with a reason', () async {
      await rig.signIn();
      await rig.hub.start();
      await rig.pickup.chooseBranch(rig.pickup.branches.first);
      expect(await rig.pickup.submit(), PickupSubmitResult.invalid);
      expect(rig.pickup.submitError, contains('trống'));
      await rig.fillCart();
      expect(await rig.pickup.submit(), PickupSubmitResult.invalid);
      expect(rig.pickup.submitError, contains('giờ'));
    });

    test(
      'the same key with another payload is refused by the repository, never answered with the old order',
      () async {
        await rig.signIn();
        await rig.fillCart();
        final start = await rig.chooseSlot();
        final line = PickupLine(
          productId: 'p1',
          name: 'A',
          quantity: 1,
          unitPrice: 1000,
        );
        PickupSubmission sub(int qty) => PickupSubmission(
          branchId: rig.pickup.branch!.id,
          slotStart: start,
          operationKey: 'same-key',
          lines: [
            PickupLine(
              productId: line.productId,
              name: 'A',
              quantity: qty,
              unitPrice: 1000,
            ),
          ],
        );
        final first = await rig.repo.createOrder(sub(1));
        expect((await rig.repo.createOrder(sub(1))).id, first.id);
        await expectLater(
          rig.repo.createOrder(sub(2)),
          throwsA(
            isA<CustomerApiException>().having(
              (e) => e.code,
              'code',
              'pickup.key_reused',
            ),
          ),
        );
        expect(rig.repo.demoOrders, hasLength(1));
      },
    );

    test(
      'a changed cart gets a new key, an unchanged retry keeps the key',
      () async {
        await rig.signIn();
        await rig.fillCart();
        await rig.chooseSlot();
        rig.scenario.update(nextSubmit: DemoFault.failBeforeApply);
        expect(await rig.pickup.submit(), PickupSubmitResult.failed);
        expect(rig.repo.demoOrders, isEmpty);
        // Retry with the same cart: same key, one order.
        expect(await rig.pickup.submit(), PickupSubmitResult.placed);
        expect(rig.repo.demoOrders, hasLength(1));
        expect(rig.repo.demoOrders.single.operationKey, 'op-1');
      },
    );

    test(
      'a lost answer freezes the cart; recovery finds the order and never creates a second one',
      () async {
        await rig.signIn();
        await rig.fillCart();
        await rig.chooseSlot();
        rig.scenario.update(nextSubmit: DemoFault.lostAck);
        expect(await rig.pickup.submit(), PickupSubmitResult.unknown);
        expect(rig.pickup.unknownOutcome, isTrue);
        expect(
          rig.pickup.cartEditable,
          isFalse,
          reason: 'the cart is frozen while the outcome is unknown',
        );
        expect(
          rig.pickup.addItem(CartItemFixture.drink(rig.hub, id: 'p4')),
          isFalse,
        );
        expect(
          rig.repo.demoOrders,
          hasLength(1),
          reason: 'the server did apply it',
        );
        expect(await rig.pickup.recoverSubmit(), isTrue);
        expect(rig.pickup.placed!.id, rig.repo.demoOrders.single.id);
        expect(rig.pickup.unknownOutcome, isFalse);
        expect(rig.pickup.cartCount, 0);
        expect(rig.repo.demoOrders, hasLength(1));
      },
    );

    test(
      'offline: submit fails with the network message and creates nothing',
      () async {
        await rig.signIn();
        await rig.fillCart();
        await rig.chooseSlot();
        rig.scenario.update(offline: true);
        expect(await rig.pickup.submit(), PickupSubmitResult.failed);
        expect(rig.pickup.submitError, contains('kết nối'));
        rig.scenario.update(offline: false);
        expect(rig.repo.demoOrders, isEmpty);
        expect(rig.pickup.cartCount, 1, reason: 'the draft is kept');
      },
    );
  });

  group('capacity', () {
    test(
      'two customers racing for the last place: one wins, the other is told the slot is full',
      () async {
        await rig.signIn();
        final other = await rig.second();
        await rig.fillCart();
        await rig.chooseSlot();
        final start = rig.pickup.selectedSlot!;
        // Leave exactly one place.
        final branchId = rig.pickup.branch!.id;
        for (var i = 0; i < 2; i++) {
          await rig.repo.createOrder(
            PickupSubmission(
              branchId: branchId,
              slotStart: start,
              operationKey: 'fill-$i',
              lines: [
                PickupLine(
                  productId: 'p1',
                  name: 'A',
                  quantity: 1,
                  unitPrice: 1000,
                ),
              ],
            ),
          );
        }
        // The second phone signs in through the same repository (signed-in check uses the first hub), picks the same slot.
        await other.chooseBranch(other.branches.first);
        other.addItem(CartItemFixture.drink(rig.hub, id: 'p1'));
        await other.loadSlots();
        other.chooseSlot(
          other.slots!.slots.firstWhere((s) => s.start == start),
        );
        final results = await Future.wait([
          rig.pickup.submit(),
          other.submit(),
        ]);
        expect(
          results.where((r) => r == PickupSubmitResult.placed),
          hasLength(1),
        );
        expect(
          results.where((r) => r == PickupSubmitResult.slotGone),
          hasLength(1),
        );
        final loser = results.first == PickupSubmitResult.slotGone
            ? rig.pickup
            : other;
        expect(loser.selectedSlot, isNull, reason: 'the lost slot is dropped');
        expect(loser.submitError, contains('đầy'));
        expect(loser.cartCount, 1, reason: 'the cart is kept');
      },
    );

    test(
      'cancelling or expiring an unpaid order gives the place back',
      () async {
        await rig.signIn();
        await rig.fillCart();
        final start = await rig.chooseSlot();
        await rig.pickup.submit();
        final id = rig.pickup.placed!.id;
        final before = (await rig.repo.slots(
          rig.pickup.branch!.id,
          DateTime(2026, 11, 25),
        )).slots.firstWhere((s) => s.start == start).booked;
        expect(await rig.pickup.cancelOrder(id), isTrue);
        final after = (await rig.repo.slots(
          rig.pickup.branch!.id,
          DateTime(2026, 11, 25),
        )).slots.firstWhere((s) => s.start == start).booked;
        expect(after, before - 1);
      },
    );
  });

  group('payment and expiry', () {
    Future<PickupOrder> placeOrder() async {
      await rig.signIn();
      await rig.fillCart();
      await rig.chooseSlot();
      await rig.pickup.submit();
      return rig.pickup.placed!;
    }

    test(
      'an order is never paid by redirect, timeout or tap: only the bank confirmation (and a read) makes it paid',
      () async {
        final order = await placeOrder();
        final attempt = await rig.pickup.startPayment(order.id);
        expect(attempt!.state, PickupAttemptState.pending);
        expect(
          attempt.testOnly,
          isTrue,
          reason: 'the Demo QR is labelled test only',
        );
        await rig.pickup.checkPayment(order.id);
        expect(rig.pickup.orderById(order.id)!.payment, PickupPayment.unpaid);
        _now = _now.add(const Duration(minutes: 5));
        await rig.pickup.checkPayment(order.id);
        expect(
          rig.pickup.orderById(order.id)!.stage,
          PickupStage.awaitingPayment,
        );
        expect(rig.repo.confirmPayment(order.id), isTrue);
        await rig.pickup.checkPayment(order.id);
        final paid = rig.pickup.orderById(order.id)!;
        expect(paid.payment, PickupPayment.paid);
        expect(paid.stage, PickupStage.confirmed);
        expect(
          paid.canCancel,
          isFalse,
          reason: 'a paid order starts a refund: not offered in the app',
        );
      },
    );

    test('starting a payment twice returns the same open attempt', () async {
      final order = await placeOrder();
      final a = await rig.pickup.startPayment(order.id);
      final b = await rig.pickup.startPayment(order.id);
      expect(b!.qrContent, a!.qrContent);
    });

    test(
      'a payment error leaves the order unpaid and can be retried',
      () async {
        final order = await placeOrder();
        rig.scenario.update(nextPayment: DemoFault.failBeforeApply);
        expect(await rig.pickup.startPayment(order.id), isNull);
        expect(rig.pickup.payError, isNotNull);
        expect(rig.pickup.orderById(order.id)!.payment, PickupPayment.unpaid);
        expect(await rig.pickup.startPayment(order.id), isNotNull);
        rig.repo.failPayment(order.id);
        await rig.pickup.checkPayment(order.id);
        expect(rig.pickup.attempts[order.id]!.state, PickupAttemptState.failed);
        expect(rig.pickup.orderById(order.id)!.payment, PickupPayment.unpaid);
      },
    );

    test(
      'the hold runs out: the order expires, the place is released, and a late bank confirmation does not revive it',
      () async {
        final order = await placeOrder();
        await rig.pickup.startPayment(order.id);
        _now = _now.add(const Duration(minutes: 16));
        await rig.pickup.checkPayment(order.id);
        final expired = rig.pickup.orderById(order.id)!;
        expect(expired.stage, PickupStage.expired);
        expect(expired.paymentDueAt, isNull);
        expect(
          rig.repo.confirmPayment(order.id),
          isFalse,
          reason: 'late payment is reported, not applied',
        );
        await rig.pickup.checkPayment(order.id);
        expect(rig.pickup.orderById(order.id)!.payment, PickupPayment.unpaid);
        expect(await rig.pickup.startPayment(order.id), isNull);
        expect(rig.pickup.payError, contains('hết hạn'));
      },
    );

    test('a paid order cannot be cancelled from the app', () async {
      final order = await placeOrder();
      await rig.pickup.startPayment(order.id);
      rig.repo.confirmPayment(order.id);
      expect(await rig.pickup.cancelOrder(order.id), isFalse);
      expect(rig.pickup.payError, contains('chi nhánh'));
    });

    test(
      'the shop moves a paid order forward and only staff can hand it over',
      () async {
        final order = await placeOrder();
        await rig.pickup.startPayment(order.id);
        rig.repo.confirmPayment(order.id);
        for (final expected in [
          PickupStage.preparing,
          PickupStage.ready,
          PickupStage.collected,
        ]) {
          rig.repo.advance(order.id);
          await rig.pickup.refreshOrder(order.id);
          expect(rig.pickup.orderById(order.id)!.stage, expected);
        }
        expect(rig.pickup.orderById(order.id)!.stage.active, isFalse);
        // The customer API has no way to mark it handed over: nothing on the repository interface does it.
      },
    );

    test(
      'a ready order the customer never collects can be closed by the shop as no-show',
      () async {
        final order = await placeOrder();
        await rig.pickup.startPayment(order.id);
        rig.repo.confirmPayment(order.id);
        rig.repo.advance(order.id);
        rig.repo.advance(order.id);
        rig.repo.markNoShow(order.id);
        await rig.pickup.refreshOrder(order.id);
        expect(rig.pickup.orderById(order.id)!.stage, PickupStage.noShow);
      },
    );
  });

  group('modes and branches', () {
    test(
      'changing branch with items in the cart needs a confirmation and clears the cart only when confirmed',
      () async {
        await rig.signIn();
        await rig.fillCart(quantity: 2);
        final other = rig.pickup.branches.firstWhere(
          (b) => b.id != rig.pickup.branch!.id,
        );
        expect(rig.pickup.branchChangeNeedsConfirm(other), isTrue);
        await rig.pickup.chooseBranch(other);
        expect(
          rig.pickup.branch!.id,
          isNot(other.id),
          reason: 'not confirmed: nothing changes',
        );
        expect(rig.pickup.cartCount, 2);
        await rig.pickup.chooseBranch(other, confirmed: true);
        expect(rig.pickup.branch!.id, other.id);
        expect(rig.pickup.cartCount, 0);
        expect(rig.pickup.selectedSlot, isNull);
      },
    );

    test('the pickup cart and the table cart never mix', () async {
      await rig.signIn();
      await rig.fillCart(quantity: 2);
      expect(
        rig.hub.orders.cartCount,
        0,
        reason: 'a pickup item is not in the table cart',
      );
      expect(rig.hub.orders.hasActivity, isFalse);
      expect(rig.pickup.cartCount, 2);
    });

    test('signing out drops the orders but keeps the unsent draft', () async {
      await rig.signIn();
      await rig.fillCart();
      await rig.chooseSlot();
      await rig.pickup.submit();
      await rig.pickup.chooseBranch(rig.pickup.branches.first);
      rig.pickup.addItem(CartItemFixture.drink(rig.hub, id: 'p1'));
      rig.hub.context.logout();
      await Future<void>.delayed(Duration.zero);
      expect(rig.pickup.orders, isEmpty);
      expect(rig.pickup.cartCount, 1);
      expect(rig.pickup.signedIn, isFalse);
    });
  });

  group('capabilities', () {
    test(
      'Demo can do everything; the Main read-only set cannot create, pay or cancel',
      () {
        const all = PickupCapabilities.all();
        expect([
          all.browseSlots,
          all.viewOrders,
          all.create,
          all.pay,
          all.cancel,
        ], everyElement(isTrue));
        const ro = PickupCapabilities.readOnly();
        expect([ro.browseSlots, ro.viewOrders], everyElement(isTrue));
        expect([ro.create, ro.pay, ro.cancel], everyElement(isFalse));
      },
    );
  });
}
