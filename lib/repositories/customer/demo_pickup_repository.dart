import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/customer/pickup_models.dart';
import 'customer_demo_fixtures.dart';
import 'demo_customer_repository.dart';
import 'pickup_repository.dart';

/// Local, in-memory pre-order backend for Demo Mode. It follows the rules the real Backend applies today (slot grid, cut-off, capacity,
/// payment hold, idempotency) but, unlike it, refuses the same key with another payload. Nothing here is real money: the QR is test-only.
class DemoPickupRepository extends ChangeNotifier implements PickupRepository {
  DemoPickupRepository({
    DateTime Function()? clock,
    DemoCustomerScenario? scenario,
    bool Function()? signedIn,
    this.hold = const Duration(minutes: 15),
    this.slotMinutes = 15,
    this.capacityPerSlot = 3,
    this.cutoffMinutes = 10,
    this.advanceDays = 1,
  }) : _clock = clock ?? DateTime.now,
       scenario = scenario ?? DemoCustomerScenario(),
       _signedIn = signedIn ?? (() => true);

  final DateTime Function() _clock;
  final DemoCustomerScenario scenario;
  final bool Function() _signedIn;
  final Duration hold;
  final int slotMinutes, capacityPerSlot, cutoffMinutes, advanceDays;

  static const openHour = 7, closeHour = 22;

  final _orders = <String, PickupOrder>{};
  final _byKey = <String, ({String signature, String orderId})>{};
  final _attempts = <String, PickupPaymentAttempt>{};
  final _extra = <String, int>{};
  var _seq = 0;

  @override
  PickupCapabilities get capabilities => const PickupCapabilities.all();
  @override
  bool get supportsKeyLookup => true;

  Future<void> _gate() async {
    if (scenario.latency > Duration.zero) {
      await Future<void>.delayed(scenario.latency);
    }
    if (scenario.offline) {
      throw const CustomerApiException(
        'Không có kết nối mạng. Hãy kiểm tra Internet rồi thử lại.',
      );
    }
    if (!_signedIn()) {
      throw const CustomerApiException(
        'Hãy đăng nhập để đặt trước.',
        code: 'auth.required',
      );
    }
  }

  static bool _voided(PickupStage stage) => switch (stage) {
    PickupStage.expired ||
    PickupStage.cancelled ||
    PickupStage.noShow ||
    PickupStage.unfulfillable ||
    PickupStage.refundPending => true,
    _ => false,
  };

  /// Places already taken on a slot: a few slots are pre-booked so "đầy" can be seen in Demo, plus the orders of this phone.
  int _booked(String branchId, DateTime start) {
    var count = 0;
    final index = (start.hour * 60 + start.minute) ~/ slotMinutes;
    if (index % 5 == 2) count = capacityPerSlot;
    count += _extra['$branchId|${start.toIso8601String()}'] ?? 0;
    for (final order in _orders.values) {
      if (order.branchId == branchId &&
          order.slotStart == start &&
          !_voided(_sync(order).stage)) {
        count++;
      }
    }
    return count;
  }

  @override
  Future<PickupSlots> slots(String branchId, DateTime day) async {
    await _gate();
    return _buildSlots(branchId, day);
  }

  PickupSlots _buildSlots(String branchId, DateTime day) {
    final now = _clock();
    final date = DateTime(day.year, day.month, day.day);
    final today = DateTime(now.year, now.month, now.day);
    final inRange =
        !date.isBefore(today) &&
        !date.isAfter(today.add(Duration(days: advanceDays)));
    final slots = <PickupSlot>[];
    if (inRange) {
      for (
        var start = DateTime(date.year, date.month, date.day, openHour);
        start.hour < closeHour && start.day == date.day;
        start = start.add(Duration(minutes: slotMinutes))
      ) {
        final locked = !now.isBefore(
          start.subtract(Duration(minutes: cutoffMinutes)),
        );
        final booked = _booked(branchId, start);
        slots.add(
          PickupSlot(
            start: start,
            end: start.add(Duration(minutes: slotMinutes)),
            capacity: capacityPerSlot,
            booked: booked,
            locked: locked,
            available: !locked && booked < capacityPerSlot,
          ),
        );
      }
    }
    return PickupSlots(
      branchId: branchId,
      day: date,
      slotMinutes: slotMinutes,
      cutoffMinutes: cutoffMinutes,
      slots: slots,
    );
  }

  @override
  Future<PickupOrder> createOrder(PickupSubmission submission) async {
    await _gate();
    final fault = scenario.nextSubmit;
    scenario.nextSubmit = DemoFault.none;
    if (fault == DemoFault.failBeforeApply) {
      throw const CustomerApiException(
        'Máy chủ tạm thời không phản hồi. Đơn chưa được tạo.',
      );
    }
    final seen = _byKey[submission.operationKey];
    if (seen != null) {
      if (seen.signature != submission.signature) {
        throw const CustomerApiException(
          'Nội dung đơn đã thay đổi so với lần gửi trước. Hãy kiểm tra lại giỏ.',
          code: 'pickup.key_reused',
        );
      }
      return _sync(_orders[seen.orderId]!);
    }
    if (submission.lines.isEmpty) {
      throw const CustomerApiException('Giỏ đặt trước đang trống.');
    }
    final start = submission.slotStart;
    final slot = _buildSlots(
      submission.branchId,
      start,
    ).slots.where((s) => s.start == start).firstOrNull;
    if (slot == null) {
      throw const CustomerApiException(
        'Khung giờ này không hợp lệ. Hãy chọn lại giờ lấy.',
        code: 'pickup.slot_invalid',
      );
    }
    if (slot.locked) {
      throw const CustomerApiException(
        'Khung giờ này đã khóa nhận đơn. Hãy chọn giờ khác.',
        code: 'pickup.slot_locked',
      );
    }
    if (slot.full) {
      throw const CustomerApiException(
        'Khung giờ này vừa đầy. Hãy chọn giờ khác.',
        code: 'pickup.slot_full',
      );
    }
    final now = _clock();
    final id = 'pickup-${++_seq}';
    final order = PickupOrder(
      id: id,
      code: 'PT-${(1000 + _seq)}',
      branchId: submission.branchId,
      branchName: _branchName(submission.branchId),
      slotStart: submission.slotStart,
      lines: submission.lines,
      total: submission.lines.fold(0, (sum, l) => sum + l.total),
      payment: PickupPayment.unpaid,
      stage: PickupStage.awaitingPayment,
      createdAt: now,
      paymentDueAt: now.add(hold),
      note: submission.note,
      operationKey: submission.operationKey,
    );
    _orders[id] = order;
    _byKey[submission.operationKey] = (
      signature: submission.signature,
      orderId: id,
    );
    notifyListeners();
    if (fault == DemoFault.lostAck) {
      throw const CustomerApiException(
        'Mất kết nối khi đang gửi đơn. Đơn có thể đã được tạo.',
        outcomeUnknown: true,
      );
    }
    return order;
  }

  String _branchName(String id) => CustomerDemoFixtures.branches
      .firstWhere(
        (b) => b.id == id,
        orElse: () => const CustomerBranch(id: '', name: 'Chi nhánh'),
      )
      .name;

  /// Applies the clock to an order: an unpaid order past its hold is released, like the Backend's expiry worker.
  PickupOrder _sync(PickupOrder order) {
    final due = order.paymentDueAt;
    if (order.stage == PickupStage.awaitingPayment &&
        due != null &&
        !_clock().isBefore(due)) {
      final expired = order.copyWith(
        stage: PickupStage.expired,
        clearDue: true,
      );
      _orders[order.id] = expired;
      final attempt = _attempts[order.id];
      if (attempt != null && attempt.state == PickupAttemptState.pending) {
        _attempts[order.id] = PickupPaymentAttempt(
          orderId: order.id,
          state: PickupAttemptState.cancelled,
          amount: attempt.amount,
          testOnly: true,
        );
      }
      return expired;
    }
    return order;
  }

  @override
  Future<PickupOrder?> findByKey(String operationKey) async {
    await _gate();
    final seen = _byKey[operationKey];
    return seen == null ? null : _sync(_orders[seen.orderId]!);
  }

  @override
  Future<List<PickupOrder>> myOrders() async {
    await _gate();
    final list = [for (final o in _orders.values.toList()) _sync(o)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<PickupOrder> order(String id) async {
    await _gate();
    final order = _orders[id];
    if (order == null) {
      throw const CustomerApiException('Không tìm thấy đơn đặt trước.');
    }
    return _sync(order);
  }

  @override
  Future<PickupPaymentAttempt> startPayment(String orderId) async {
    await _gate();
    final fault = scenario.nextPayment;
    scenario.nextPayment = DemoFault.none;
    if (fault == DemoFault.failBeforeApply) {
      throw const CustomerApiException(
        'Chưa tạo được mã thanh toán. Vui lòng thử lại.',
      );
    }
    final order = _sync(_orders[orderId]!);
    if (order.payment == PickupPayment.paid) {
      throw const CustomerApiException(
        'Đơn này đã được thanh toán.',
        code: 'payment.already_paid',
      );
    }
    if (order.stage != PickupStage.awaitingPayment) {
      throw const CustomerApiException(
        'Đơn đã hết hạn hoặc đã hủy, không thể thanh toán.',
        code: 'payment.order_cancelled',
      );
    }
    final existing = _attempts[orderId];
    if (existing != null && existing.state == PickupAttemptState.pending) {
      return existing;
    }
    final attempt = PickupPaymentAttempt(
      orderId: orderId,
      state: PickupAttemptState.pending,
      amount: order.total,
      qrContent: 'AICOS-TEST-ONLY|${order.code}|${order.total}',
      expiresAt: order.paymentDueAt,
      testOnly: true,
    );
    _attempts[orderId] = attempt;
    notifyListeners();
    return attempt;
  }

  @override
  Future<PickupPaymentAttempt?> paymentAttempt(String orderId) async {
    await _gate();
    if (_orders[orderId] != null) _sync(_orders[orderId]!);
    return _attempts[orderId];
  }

  /// The Demo has no provider to ask: reading is all there is.
  @override
  Future<PickupPaymentAttempt?> verifyPayment(String orderId) =>
      paymentAttempt(orderId);

  @override
  Future<PickupOrder> cancel(String orderId) async {
    await _gate();
    final order = _sync(_orders[orderId]!);
    if (order.stage != PickupStage.awaitingPayment) {
      throw const CustomerApiException(
        'Đơn này không hủy được trên ứng dụng. Hãy liên hệ chi nhánh.',
        code: 'pickup.cancel_not_allowed',
      );
    }
    final cancelled = order.copyWith(
      stage: PickupStage.cancelled,
      clearDue: true,
    );
    _orders[orderId] = cancelled;
    final attempt = _attempts[orderId];
    if (attempt != null && attempt.state == PickupAttemptState.pending) {
      _attempts[orderId] = PickupPaymentAttempt(
        orderId: orderId,
        state: PickupAttemptState.cancelled,
        amount: attempt.amount,
        testOnly: true,
      );
    }
    notifyListeners();
    return cancelled;
  }

  // ---- Demo driver: plays the bank and the shop. Not reachable from Main-API mode. -----------------------------------------------

  /// The test bank confirms the payment. An order that already expired or was cancelled is **not** revived: the late payment is reported.
  /// Returns false in that case.
  bool confirmPayment(String orderId) {
    final order = _orders[orderId];
    final attempt = _attempts[orderId];
    if (order == null || attempt == null) return false;
    final current = _sync(order);
    if (current.stage != PickupStage.awaitingPayment ||
        attempt.state != PickupAttemptState.pending) {
      return false;
    }
    _orders[orderId] = current.copyWith(
      payment: PickupPayment.paid,
      stage: PickupStage.confirmed,
      clearDue: true,
    );
    _attempts[orderId] = PickupPaymentAttempt(
      orderId: orderId,
      state: PickupAttemptState.confirmed,
      amount: attempt.amount,
      testOnly: true,
    );
    notifyListeners();
    return true;
  }

  void failPayment(String orderId) {
    final attempt = _attempts[orderId];
    if (attempt == null || attempt.state != PickupAttemptState.pending) return;
    _attempts[orderId] = PickupPaymentAttempt(
      orderId: orderId,
      state: PickupAttemptState.failed,
      amount: attempt.amount,
      testOnly: true,
    );
    notifyListeners();
  }

  /// The shop moves a paid order forward: confirmed → preparing → ready → collected.
  void advance(String orderId) {
    final order = _orders[orderId];
    if (order == null) return;
    final next = switch (_sync(order).stage) {
      PickupStage.confirmed => PickupStage.preparing,
      PickupStage.preparing => PickupStage.ready,
      PickupStage.ready => PickupStage.collected,
      _ => null,
    };
    if (next == null) return;
    _orders[orderId] = order.copyWith(stage: next);
    notifyListeners();
  }

  void markNoShow(String orderId) {
    final order = _orders[orderId];
    if (order == null || _sync(order).stage != PickupStage.ready) return;
    _orders[orderId] = order.copyWith(stage: PickupStage.noShow);
    notifyListeners();
  }

  /// Runs the payment hold out now (the expiry worker's work).
  void expireNow(String orderId) {
    final order = _orders[orderId];
    if (order == null || order.stage != PickupStage.awaitingPayment) return;
    _orders[orderId] = order.copyWith(paymentDueAt: _clock());
    _sync(_orders[orderId]!);
    notifyListeners();
  }

  /// Fills a slot as if other customers took the last places (for the "vừa đầy" case).
  void fillSlot(String branchId, DateTime start) {
    final key = '$branchId|${start.toIso8601String()}';
    final taken = _booked(branchId, start);
    _extra[key] =
        (_extra[key] ?? 0) +
        (capacityPerSlot - taken).clamp(0, capacityPerSlot);
    notifyListeners();
  }

  List<PickupOrder> get demoOrders => _orders.values.toList();
}
