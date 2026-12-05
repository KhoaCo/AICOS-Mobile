import '../../config/main_backend_config.dart';
import '../../models/customer/customer_models.dart';
import '../../models/customer/pickup_models.dart';
import '../../models/main_operations.dart';
import 'main_customer_repository.dart';
import 'main_voucher_repository.dart';
import 'pickup_repository.dart';

/// Pre-order (pickup) against the real Backend: real slots (`GET /orders/pickup-slots/available`) and the customer's own pickup orders
/// (`GET /orders/mine`, `GET /orders/{id}`) always; placing (`POST /orders/pickup`), paying (`POST /payments/transactions` by order id) and
/// cancelling an unpaid order (`POST /orders/{id}/cancel`) only when [ordering] is on (`AICOS_PICKUP_ORDERING`, off by default).
/// The app never reports a success the server did not give: an order is paid only when the Payment service says so.
/// Every call carries the signed-in member's token through [MainCustomerRepository.memberJson]; no Staff or Cashier endpoint is used, and
/// prices and amounts always come from the server (menu price at placing, the order's own total at paying).
class MainPickupRepository implements PickupRepository {
  MainPickupRepository(this._customers, {bool? ordering, String? provider})
    : ordering = ordering ?? MainBackendConfig.pickupOrdering,
      _provider = provider ?? MainBackendConfig.pickupProvider;
  final MainCustomerRepository _customers;
  final bool ordering;
  final String _provider;
  static const _payments = '/api/v1/payments/transactions';

  static const notEnabled =
      'Đặt trước và thanh toán chưa mở ở bản này. Bạn vẫn xem được khung giờ và đơn đã có.';
  static const _malformed =
      'Dữ liệu từ máy chủ không đúng định dạng. Vui lòng thử lại sau.';
  static const _orders = '/api/v1/orders';

  @override
  PickupCapabilities get capabilities => ordering
      ? const PickupCapabilities.all()
      : const PickupCapabilities.readOnly();

  @override
  bool get supportsKeyLookup => false;

  T _guard<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<PickupSlots> slots(String branchId, DateTime day) async {
    final date =
        '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final json = await _customers.memberJson(
      'GET',
      '$_orders/pickup-slots/available?branchId=${Uri.encodeQueryComponent(branchId)}&date=$date',
    );
    return _guard(
      () => MainPickupMappers.slots(jsonObject(json), branchId, day),
    );
  }

  @override
  Future<List<PickupOrder>> myOrders() async {
    final json = await _customers.memberJson('GET', '$_orders/mine?limit=50');
    return _guard(
      () => [
        for (final raw in jsonObjects(json))
          ?MainPickupMappers.order(
            raw,
            branchName: _customers.knownBranchName,
            now: DateTime.now(),
          ),
      ],
    );
  }

  @override
  Future<PickupOrder> order(String id) async {
    final json = await _customers.memberJson(
      'GET',
      '$_orders/${Uri.encodeComponent(id)}',
    );
    final order = _guard(
      () => MainPickupMappers.order(
        jsonObject(json),
        branchName: _customers.knownBranchName,
        now: DateTime.now(),
      ),
    );
    if (order == null) {
      throw const CustomerApiException('Đây không phải đơn đặt trước.');
    }
    return order;
  }

  // ---- Placing, paying, cancelling: only with [ordering] on. ---------------------------------------------------------------------

  CustomerApiException get _off =>
      const CustomerApiException(notEnabled, code: 'pickup.not_enabled');

  static CustomerApiException _vietnamese(CustomerApiException e) {
    final message = switch (e.code) {
      'pickup.slot_full' => 'Khung giờ này vừa đầy. Hãy chọn giờ khác.',
      'pickup.slot_locked' =>
        'Khung giờ này đã khóa nhận đơn. Hãy chọn giờ khác.',
      'pickup.invalid_slot' ||
      'pickup.too_far_ahead' => 'Khung giờ không hợp lệ. Hãy chọn lại giờ lấy.',
      'payment.already_paid' => 'Đơn này đã được thanh toán.',
      'payment.payos_failed' =>
        'Cổng payOS chưa tạo được mã QR. Hãy thử lại sau ít phút.',
      'payment.order_cancelled' || 'payment.order_closed' =>
        'Đơn đã hết hạn hoặc đã hủy, không thể thanh toán.',
      'payment.method_unavailable' =>
        'Chi nhánh chưa bật hình thức thanh toán này.',
      'payment.amount_mismatch' =>
        'Số tiền của đơn đã thay đổi. Hãy mở lại đơn rồi thử lại.',
      'payment.online_pending' =>
        'Đang có một giao dịch chưa xử lý xong cho đơn này. Hãy kiểm tra thanh toán.',
      _ => e.message,
    };
    return message == e.message
        ? e
        : CustomerApiException(
            message,
            code: e.code,
            outcomeUnknown: e.outcomeUnknown,
          );
  }

  Future<T> _translated<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on CustomerApiException catch (e) {
      final voucher = MainVoucherRepository.translate(e, codeSent: false);
      throw identical(voucher, e) ? _vietnamese(e) : voucher;
    }
  }

  @override
  Future<PickupOrder> createOrder(PickupSubmission submission) async {
    if (!ordering) throw _off;
    final json = await _translated(
      () => _customers.memberJson(
        'POST',
        '$_orders/pickup',
        headers: {'Idempotency-Key': submission.operationKey},
        mayHaveApplied: true,
        body: {
          'branchId': submission.branchId,
          'slotStartUtc': submission.slotStart.toUtc().toIso8601String(),
          if (submission.note.isNotEmpty) 'note': submission.note,
          if (submission.promotionCode.isNotEmpty)
            'promotionCode': submission.promotionCode,
          'items': [
            for (final line in submission.lines)
              {
                'productId': line.productId,
                'quantity': line.quantity,
                'optionIds': line.optionIds,
                if (line.note.isNotEmpty) 'note': line.note,
              },
          ],
        },
      ),
    );
    return _guard(() => _orderOf(jsonObject(json)));
  }

  PickupOrder _orderOf(JsonObject map) {
    final order = MainPickupMappers.order(
      map,
      branchName: _customers.knownBranchName,
      now: DateTime.now(),
    );
    if (order == null) {
      throw const CustomerApiException('Đây không phải đơn đặt trước.');
    }
    return order;
  }

  /// No lookup by key on the server: the controller sends the same request again (same key, same payload) to learn the outcome.
  @override
  Future<PickupOrder?> findByKey(String operationKey) async => null;

  @override
  Future<PickupPaymentAttempt> startPayment(String orderId) async {
    if (!ordering) throw _off;
    // The amount is the order's own total as the server holds it, never a number the app computed.
    final order = jsonObject(
      await _translated(
        () => _customers.memberJson(
          'GET',
          '$_orders/${Uri.encodeComponent(orderId)}',
        ),
      ),
    );
    final json = await _translated(
      () => _customers.memberJson(
        'POST',
        _payments,
        body: {
          'orderId': orderId,
          'branchId': order['branchId'],
          'amount': order['finalAmount'],
          'providerCode': _provider,
          'description': 'AICOS ${order['orderCode']}',
        },
      ),
    );
    return _guard(() => MainPickupMappers.attempt(jsonObject(json), _provider));
  }

  @override
  Future<PickupPaymentAttempt?> paymentAttempt(String orderId) async {
    if (!ordering) return null;
    final json = await _translated(
      () => _customers.memberJson(
        'GET',
        '$_payments?orderId=${Uri.encodeQueryComponent(orderId)}&limit=5',
      ),
    );
    return _guard(() {
      final rows = jsonObjects(json);
      return rows.isEmpty
          ? null
          : MainPickupMappers.attempt(rows.first, _provider);
    });
  }

  @override
  Future<PickupPaymentAttempt?> verifyPayment(String orderId) async {
    final current = await paymentAttempt(orderId);
    final id = current?.paymentId;
    if (current == null ||
        id == null ||
        current.testOnly ||
        current.state != PickupAttemptState.pending) {
      return current;
    }
    // The webhook may be late or never arrive (a tunnel that is down, a lost call): ask the provider through the Payment service.
    // A failed query never loses what is already known.
    try {
      final json = await _translated(
        () => _customers.memberJson(
          'POST',
          '$_payments/${Uri.encodeComponent(id)}/query',
        ),
      );
      return _guard(
        () => MainPickupMappers.attempt(jsonObject(json), _provider),
      );
    } on CustomerApiException {
      return current;
    }
  }

  @override
  Future<PickupOrder> cancel(String orderId) async {
    if (!ordering) throw _off;
    final json = await _translated(
      () => _customers.memberJson(
        'POST',
        '$_orders/${Uri.encodeComponent(orderId)}/cancel',
        body: {'reason': 'Khách hủy đơn đặt trước chưa thanh toán'},
      ),
    );
    return _guard(() => _orderOf(jsonObject(json)));
  }
}

/// Backend JSON → pickup models. Derives the customer's stage from the existing order and payment status; adds no status of its own.
class MainPickupMappers {
  const MainPickupMappers._();

  static PickupSlots slots(JsonObject map, String branchId, DateTime day) =>
      PickupSlots(
        branchId: branchId,
        day: DateTime(day.year, day.month, day.day),
        slotMinutes: (map['slotMinutes'] as num).toInt(),
        cutoffMinutes: (map['cutoffMinutes'] as num).toInt(),
        slots: [
          for (final raw in jsonObjects(map['slots']))
            PickupSlot(
              start: DateTime.parse(
                (raw['startUtc'] ?? raw['start']) as String,
              ).toLocal(),
              end: DateTime.parse(
                (raw['endUtc'] ?? raw['end']) as String,
              ).toLocal(),
              capacity: (raw['capacity'] as num).toInt(),
              booked: (raw['booked'] as num).toInt(),
              locked: raw['locked'] as bool,
              available: raw['available'] as bool,
            ),
        ],
      );

  /// A pickup order of `/orders/mine` or `/orders/{id}`; null for any other order (dine-in, or takeaway without a slot).
  static PickupOrder? order(
    JsonObject map, {
    required String? Function(String branchId) branchName,
    required DateTime now,
  }) {
    final slot = map['pickupSlotStartUtc'] as String?;
    if (map['type'] != 'Takeaway' || slot == null) return null;
    final branchId = map['branchId'] as String;
    final status = map['status'] as String?;
    final paymentStatus = map['paymentStatus'] as String?;
    final due = (map['paymentDueAtUtc'] as String?) == null
        ? null
        : DateTime.parse(map['paymentDueAtUtc'] as String).toLocal();
    final payment = switch (paymentStatus) {
      'Paid' => PickupPayment.paid,
      'Refunded' => PickupPayment.refunded,
      _ => PickupPayment.unpaid,
    };
    final stage = stageOf(
      status: status,
      payment: payment,
      refundStatus: map['refundStatus'] as String?,
      cancelledReason: map['cancelledReason'] as String?,
      dueAt: due,
      now: now,
    );
    final items = map['items'] == null
        ? const <JsonObject>[]
        : jsonObjects(map['items']);
    return PickupOrder(
      id: map['id'] as String,
      code: map['orderCode'] as String,
      branchId: branchId,
      branchName: branchName(branchId),
      slotStart: DateTime.parse(slot).toLocal(),
      createdAt: DateTime.parse(map['createdAtUtc'] as String).toLocal(),
      paymentDueAt: stage == PickupStage.awaitingPayment ? due : null,
      total: money(map['finalAmount']),
      discount: map['discountAmount'] == null
          ? 0
          : money(map['discountAmount']),
      promotionCode: (map['promotionCode'] as String?)?.trim(),
      payment: payment,
      stage: stage,
      note: (map['note'] as String?) ?? '',
      lines: [
        for (final raw in items)
          PickupLine(
            productId: raw['productId'] as String,
            name: (raw['productName'] as String).trim(),
            quantity: (raw['quantity'] as num).toInt(),
            unitPrice: money(raw['unitPrice']),
            note: ((raw['note'] as String?) ?? '').trim(),
            optionLabels: [
              if (raw['options'] != null)
                for (final o in jsonObjects(raw['options']))
                  o['name'] as String,
            ],
          ),
      ],
    );
  }

  /// A Payment-service transaction as an attempt. Only `Succeeded` (or a refund state after it) is "confirmed"; a redirect, an expiry or a
  /// missing answer never is. The QR carries the provider's verified bank (VietQR) payload, `bankQrPayload`; the checkout URL is a web
  /// page, so it is kept as [PickupPaymentAttempt.paymentUrl] and never drawn as a QR. The Mock provider is test-only and keeps its code.
  static PickupPaymentAttempt attempt(JsonObject map, String provider) {
    final status = map['status'] as String?;
    final testOnly = (map['method'] as String? ?? provider) == 'Mock';
    final checkoutUrl = map['checkoutUrl'] as String?;
    final bankQr = map['bankQrPayload'] as String?;
    return PickupPaymentAttempt(
      orderId: map['orderId'] as String,
      amount: money(map['amount']),
      qrContent: testOnly
          ? checkoutUrl
          : (bankQr == null || bankQr.isEmpty ? null : bankQr),
      paymentUrl: checkoutUrl,
      paymentId: map['id'] as String?,
      expiresAt: (map['expiresAtUtc'] as String?) == null
          ? null
          : DateTime.parse(map['expiresAtUtc'] as String).toLocal(),
      testOnly: testOnly,
      state: switch (status) {
        'Pending' => PickupAttemptState.pending,
        'Succeeded' ||
        'PartiallyRefunded' ||
        'Refunded' => PickupAttemptState.confirmed,
        'Failed' => PickupAttemptState.failed,
        'Expired' || 'Cancelled' => PickupAttemptState.cancelled,
        _ => PickupAttemptState.unknown,
      },
    );
  }

  /// The mapping documented in docs/CUSTOMER_PICKUP_API_MAPPING.md (section 2). An unknown status is [PickupStage.unknown], never a guess.
  static PickupStage stageOf({
    required String? status,
    required PickupPayment payment,
    required String? refundStatus,
    required String? cancelledReason,
    required DateTime? dueAt,
    required DateTime now,
  }) {
    final paid = payment != PickupPayment.unpaid;
    switch (status) {
      case 'Pending':
        if (paid) return PickupStage.confirmed;
        if (dueAt != null && !now.isBefore(dueAt)) return PickupStage.expired;
        return PickupStage.awaitingPayment;
      case 'Confirmed':
        return paid ? PickupStage.confirmed : PickupStage.awaitingPayment;
      case 'Preparing':
        return PickupStage.preparing;
      case 'Ready':
        return PickupStage.ready;
      case 'Completed':
        return PickupStage.collected;
      case 'NoShow':
        return PickupStage.noShow;
      case 'Unfulfillable':
        return PickupStage.unfulfillable;
      case 'Cancelled':
        if (paid ||
            refundStatus == 'RefundPending' ||
            refundStatus == 'Refunded') {
          return PickupStage.refundPending;
        }
        return cancelledReason == 'Not paid in time.'
            ? PickupStage.expired
            : PickupStage.cancelled;
    }
    return PickupStage.unknown;
  }
}
