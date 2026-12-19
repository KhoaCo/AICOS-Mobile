import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../models/order_creation_models.dart';
import '../product_catalog_repository.dart';
import 'customer_demo_fixtures.dart';
import 'customer_repository.dart';

enum DemoFault { none, failBeforeApply, lostAck }

/// Demo-only switches for error/offline/latency tests. Never reachable from Main-API mode.
class DemoCustomerScenario extends ChangeNotifier {
  DemoCustomerScenario({this.latency = Duration.zero});
  bool offline = false;
  Duration latency;
  DemoFault nextSubmit = DemoFault.none;
  DemoFault nextPayment = DemoFault.none;

  void update({
    bool? offline,
    Duration? latency,
    DemoFault? nextSubmit,
    DemoFault? nextPayment,
  }) {
    this.offline = offline ?? this.offline;
    this.latency = latency ?? this.latency;
    this.nextSubmit = nextSubmit ?? this.nextSubmit;
    this.nextPayment = nextPayment ?? this.nextPayment;
    notifyListeners();
  }
}

/// Local, in-memory Customer backend for Demo Mode. It owns its own state (no Staff singletons, no network).
class DemoCustomerRepository implements CustomerRepository {
  DemoCustomerRepository({
    DateTime Function()? clock,
    DemoCustomerScenario? scenario,
  }) : _clock = clock ?? DateTime.now,
       scenario = scenario ?? DemoCustomerScenario();

  final DateTime Function() _clock;
  final DemoCustomerScenario scenario;
  final _events = StreamController<CustomerEvent>.broadcast(sync: true);
  final _catalog = CustomerDemoFixtures.catalog();
  final _prices = <String, int>{};

  final _sessions = <String, TableSession>{};
  final _orders = <String, List<GuestOrder>>{};
  final _signatures = <String, String>{};
  final _attempts = <String, PaymentAttempt>{};
  final _paidAt = <String, DateTime>{};
  var _orderSeq = 0, _attemptSeq = 0, _eventSeq = 0;
  CustomerEvent? _lastEvent;

  @override
  bool get isDemo => true;
  @override
  CustomerCapabilities get capabilities => const CustomerCapabilities.all();
  @override
  Future<void> refreshCapabilities() async {}
  @override
  bool get capabilitiesKnown => true;

  // The Demo cart is a private list on the phone: the shared (server) cart does not exist here.
  static const _noSharedCart = CustomerApiException(
    'Demo dùng giỏ hàng trên máy, không có giỏ hàng chung của bàn.',
  );
  @override
  Future<SharedCart> sharedCart(String sessionId) async => throw _noSharedCart;
  @override
  Future<SharedCart> upsertSharedCartLine({
    required String sessionId,
    required String productId,
    required int quantity,
    String note = '',
    List<String> optionIds = const [],
  }) async => throw _noSharedCart;
  @override
  Future<SharedCart> setSharedCartQuantity({
    required String sessionId,
    required String lineId,
    required int quantity,
  }) async => throw _noSharedCart;
  // The Demo driver pushes its own events: there is no server to follow.
  final _live = ValueNotifier<LiveStatus>(LiveStatus.off);
  @override
  ValueListenable<LiveStatus> get liveStatus => _live;
  @override
  void watchSession(String? sessionId) {}
  @override
  Stream<CustomerEvent> get events => _events.stream;

  void dispose() => _events.close();

  Future<void> _gate() async {
    if (scenario.latency > Duration.zero) {
      await Future<void>.delayed(scenario.latency);
    }
    if (scenario.offline) {
      throw const CustomerApiException(
        'Không có kết nối mạng. Hãy kiểm tra Internet rồi thử lại.',
      );
    }
  }

  void _emit(CustomerEvent event) {
    _lastEvent = event;
    if (!_events.isClosed) _events.add(event);
  }

  @override
  Future<List<CustomerBranch>> branches() async {
    await _gate();
    return CustomerDemoFixtures.branches;
  }

  @override
  Future<List<PromoBanner>> banners() async {
    await _gate();
    return CustomerDemoFixtures.banners;
  }

  @override
  Future<List<String>> bestSellers({String? branchId}) async =>
      CustomerDemoFixtures.featuredProductIds;

  @override
  Future<ProductCatalogData> catalog({String? branchId}) async {
    await _gate();
    return ProductCatalogData(
      toppings: _catalog.toppings,
      products: [
        for (final product in _catalog.products)
          _prices.containsKey(product.id)
              ? Product(
                  id: product.id,
                  name: product.name,
                  category: product.category,
                  price: _prices[product.id]!,
                  description: product.description,
                  icon: product.icon,
                  available: product.available,
                  sizes: product.sizes,
                  allowedToppingIds: product.allowedToppingIds,
                  suggestedToppingIds: product.suggestedToppingIds,
                  supportsSugar: product.supportsSugar,
                  supportsIce: product.supportsIce,
                )
              : product,
      ],
    );
  }

  @override
  Future<IndoorLayout?> indoorLayout(String branchId) async {
    await _gate();
    return CustomerDemoFixtures.layoutFor(branchId);
  }

  @override
  Future<QrScanResult> resolveQr(String code) async {
    await _gate();
    final value = code.trim();
    if (value == 'AICOS-DEMO-EXPIRED') {
      return const QrScanFailed(QrFailure.expired);
    }
    final fixture = CustomerDemoFixtures.sessionFor(value);
    if (fixture == null) return const QrScanFailed(QrFailure.invalidFormat);
    final session = _sessions.putIfAbsent(fixture.id, () => fixture);
    switch (session.status) {
      case TableSessionStatus.closed:
        return const QrScanFailed(QrFailure.sessionClosed);
      case TableSessionStatus.paid:
        return const QrScanFailed(QrFailure.alreadyPaid);
      case TableSessionStatus.open:
        break;
    }
    if (session.checkoutLocked) {
      return const QrScanFailed(QrFailure.checkoutLocked);
    }
    final branch = CustomerDemoFixtures.branches.firstWhere(
      (b) => b.id == session.branchId,
    );
    return QrScanOk(session, branch);
  }

  @override
  Future<TableSession> refreshSession(String sessionId) async {
    await _gate();
    final session = _sessions[sessionId];
    if (session == null) {
      throw const CustomerApiException('Không tìm thấy phiên bàn.');
    }
    return session;
  }

  String _signature(List<GuestOrderLine> lines) => [
    for (final line in lines)
      '${line.productId}|${line.optionLabels.join(',')}|${line.note}|${line.quantity}|${line.unitPrice}',
  ].join(';');

  @override
  Future<GuestOrder> submitOrder({
    required TableSession session,
    required String operationKey,
    required List<GuestOrderLine> lines,
    String note = '',
    String? cartVersion,
    String? promotionCode,
  }) async {
    await _gate();
    final fault = scenario.nextSubmit;
    scenario.nextSubmit = DemoFault.none;
    final stored = _sessions[session.id];
    if (stored == null || !stored.acceptsOrders) {
      throw const CustomerApiException(
        'Phiên bàn không còn nhận thêm món. Hãy nhờ nhân viên hỗ trợ.',
      );
    }
    if (lines.isEmpty) {
      throw const CustomerApiException('Giỏ hàng đang trống.');
    }
    final mapKey = '${session.id}|$operationKey';
    final signature = '${_signature(lines)}#$note';
    final existingSignature = _signatures[mapKey];
    if (existingSignature != null) {
      if (existingSignature != signature) {
        throw const CustomerApiException(
          'Mã thao tác đã dùng cho nội dung khác. Hãy tải lại giỏ hàng.',
        );
      }
      return _orderByKey(session.id, operationKey)!;
    }
    if (fault == DemoFault.failBeforeApply) {
      throw const CustomerApiException(
        'Máy chủ tạm thời bận, đơn chưa được gửi. Hãy thử lại.',
      );
    }
    final now = _clock();
    final order = GuestOrder(
      id: 'ord-${++_orderSeq}',
      code: 'DH-${_orderSeq.toString().padLeft(4, '0')}',
      sessionId: session.id,
      round: (_orders[session.id]?.length ?? 0) + 1,
      lines: lines,
      createdAt: now,
      operationKey: operationKey,
      statusTimes: {GuestOrderStatus.received: now},
      note: note,
    );
    (_orders[session.id] ??= []).add(order);
    _signatures[mapKey] = signature;
    _emit(OrderChangedEvent('ord-${order.id}-received', order));
    _notifyOrder(order);
    if (fault == DemoFault.lostAck) {
      throw const CustomerApiException(
        'Hết thời gian chờ phản hồi. Chưa rõ đơn đã được ghi nhận hay chưa.',
        outcomeUnknown: true,
      );
    }
    return order;
  }

  GuestOrder? _orderByKey(String sessionId, String key) {
    for (final order in _orders[sessionId] ?? const <GuestOrder>[]) {
      if (order.operationKey == key) return order;
    }
    return null;
  }

  @override
  Future<GuestOrder?> findOrderByKey(String sessionId, String key) async {
    await _gate();
    return _orderByKey(sessionId, key);
  }

  SessionBill _bill(String sessionId) {
    final session = _sessions[sessionId];
    return SessionBill(
      sessionId: sessionId,
      orders: List.unmodifiable(_orders[sessionId] ?? const []),
      attempt: _attempts[sessionId],
      paid:
          session?.status == TableSessionStatus.paid ||
          session?.status == TableSessionStatus.closed,
      paidAt: _paidAt[sessionId],
    );
  }

  @override
  Future<SessionBill> bill(String sessionId) async {
    await _gate();
    return _bill(sessionId);
  }

  @override
  Future<SessionBill> requestPayment({
    required String sessionId,
    required PaymentMethod method,
    required String operationKey,
  }) async {
    await _gate();
    final fault = scenario.nextPayment;
    scenario.nextPayment = DemoFault.none;
    final session = _sessions[sessionId];
    if (session == null || session.status != TableSessionStatus.open) {
      throw const CustomerApiException(
        'Phiên bàn không còn ở trạng thái chờ thanh toán.',
      );
    }
    final existing = _attempts[sessionId];
    if (existing != null && existing.operationKey == operationKey) {
      return _bill(sessionId);
    }
    if (existing != null && existing.isPending) {
      throw const CustomerApiException(
        'Đã có yêu cầu thanh toán đang chờ xử lý cho bàn này.',
      );
    }
    final bill = _bill(sessionId);
    if (bill.total <= 0) {
      throw const CustomerApiException('Bàn chưa có món để thanh toán.');
    }
    if (fault == DemoFault.failBeforeApply) {
      throw const CustomerApiException(
        'Chưa tạo được yêu cầu thanh toán. Hãy thử lại.',
      );
    }
    final attempt = PaymentAttempt(
      id: 'pay-${++_attemptSeq}',
      method: method,
      state: PaymentAttemptState.pending,
      amount: bill.total,
      operationKey: operationKey,
      createdAt: _clock(),
      qrPayload: method == PaymentMethod.qr
          ? 'AICOS-DEMO-PAY|${session.id}|${bill.total}|$operationKey'
          : null,
    );
    _attempts[sessionId] = attempt;
    _setSession(session.copyWith(checkoutLocked: true));
    _emitBill(sessionId, attempt, 'created');
    if (fault == DemoFault.lostAck) {
      throw const CustomerApiException(
        'Hết thời gian chờ phản hồi. Chưa rõ yêu cầu thanh toán đã được ghi nhận hay chưa.',
        outcomeUnknown: true,
      );
    }
    return _bill(sessionId);
  }

  @override
  Future<SessionBill> cancelPayment(String sessionId) async {
    await _gate();
    final attempt = _attempts[sessionId];
    final session = _sessions[sessionId];
    if (attempt == null || session == null) return _bill(sessionId);
    if (!attempt.isPending) {
      throw const CustomerApiException(
        'Yêu cầu thanh toán đã có kết quả nên không thể hủy.',
      );
    }
    final cancelled = attempt.copyWith(state: PaymentAttemptState.cancelled);
    _attempts[sessionId] = cancelled;
    _setSession(session.copyWith(checkoutLocked: false));
    _emitBill(sessionId, cancelled, 'cancelled');
    return _bill(sessionId);
  }

  @override
  Future<List<CustomerNotification>> notifications() async {
    await _gate();
    final now = _clock();
    return [
      ...CustomerDemoFixtures.publicNotifications(now),
      CustomerDemoFixtures.personalNotification(now),
    ];
  }

  @override
  Future<CustomerIdentity> login(String email, String password) async {
    await _gate();
    final customer = CustomerDemoFixtures.customer;
    if (email.trim().toLowerCase() != customer.email ||
        password != CustomerDemoFixtures.customerPassword) {
      throw const CustomerApiException('Email hoặc mật khẩu chưa đúng.');
    }
    return customer.copyWith(birthday: DateTime(1998, _clock().month, 14));
  }

  @override
  Future<void> logout() async {}

  @override
  Future<void> markNotificationRead(String id) async {}

  @override
  Future<void> markAllNotificationsRead() async {}

  @override
  Future<CustomerIdentity> refreshIdentity(CustomerIdentity current) async =>
      current;

  @override
  Future<CustomerIdentity> updateProfile(
    CustomerIdentity current, {
    String? name,
    String? phone,
    DateTime? birthday,
  }) async =>
      current.copyWith(displayName: name, phone: phone, birthday: birthday);

  @override
  Future<List<CustomerVoucher>> vouchers(String customerId) async {
    await _gate();
    return customerId == CustomerDemoFixtures.customer.id
        ? CustomerDemoFixtures.vouchers
        : const [];
  }

  /// The Demo has no shop counter that attaches customers to orders, so nothing is made up.
  @override
  Future<List<CustomerLiveOrder>> liveOrders(String customerId) async =>
      const [];

  @override
  Future<List<CustomerPastOrder>> history(String customerId) async {
    await _gate();
    return customerId == CustomerDemoFixtures.customer.id
        ? CustomerDemoFixtures.pastOrders
        : const [];
  }

  @override
  Future<List<String>> suggestedProductIds(String customerId) async {
    await _gate();
    return customerId == CustomerDemoFixtures.customer.id
        ? CustomerDemoFixtures.suggestionProductIds
        : const [];
  }

  // ---- Demo driver: simulates Barista / cashier / payment provider. Labelled Demo in the UI, absent in Main mode. ----

  void _setSession(TableSession session) {
    _sessions[session.id] = session;
    _emit(
      SessionChangedEvent(
        'sess-${session.id}-${session.status.name}-${session.checkoutLocked}-${++_eventSeq}',
        session,
      ),
    );
  }

  void _emitBill(String sessionId, PaymentAttempt attempt, String tag) {
    _emit(
      PaymentChangedEvent(
        'pay-${attempt.id}-${attempt.state.name}-$tag',
        _bill(sessionId),
      ),
    );
    final text = switch (attempt.state) {
      PaymentAttemptState.pending when attempt.method == PaymentMethod.cash => (
        'Đang chờ thu ngân',
        'Yêu cầu thanh toán tiền mặt đã gửi, vui lòng chờ nhân viên đến bàn.',
      ),
      PaymentAttemptState.pending => (
        'Đang chờ chuyển khoản',
        'Hệ thống chờ xác nhận khoản chuyển cho hóa đơn của bàn.',
      ),
      PaymentAttemptState.confirmed => (
        'Thanh toán thành công',
        'Hóa đơn của bàn đã được xác nhận thanh toán.',
      ),
      PaymentAttemptState.failed => (
        'Thanh toán chưa thành công',
        'Giao dịch chưa được xác nhận. Bạn có thể chọn lại cách thanh toán.',
      ),
      _ => ('Đã hủy yêu cầu thanh toán', 'Bạn có thể tiếp tục gọi thêm món.'),
    };
    _emit(
      NotificationEvent(
        'pay-${attempt.id}-${attempt.state.name}-note',
        CustomerNotification(
          id: 'pay-${attempt.id}-${attempt.state.name}',
          kind: CustomerNotificationKind.order,
          title: text.$1,
          message: text.$2,
          createdAt: _clock(),
          sessionId: sessionId,
        ),
      ),
    );
  }

  void _notifyOrder(GuestOrder order) {
    final text = switch (order.status) {
      GuestOrderStatus.received => 'đã được ghi nhận',
      GuestOrderStatus.preparing => 'đang được pha chế',
      GuestOrderStatus.ready => 'đã sẵn sàng',
      GuestOrderStatus.served => 'đã được phục vụ',
      GuestOrderStatus.cancelled => 'đã bị hủy',
    };
    _emit(
      NotificationEvent(
        'note-${order.id}-${order.status.name}',
        CustomerNotification(
          id: 'ord-${order.id}-${order.status.name}',
          kind: CustomerNotificationKind.order,
          title: 'Đơn ${order.code} $text',
          message: 'Lượt gọi món ${order.round} · ${order.itemCount} món.',
          createdAt: _clock(),
          sessionId: order.sessionId,
          orderId: order.id,
        ),
      ),
    );
  }

  /// Moves one order forward by a single step (RECEIVED → PREPARING → READY → SERVED). Returns false if it cannot move.
  bool advanceOrder(String orderId) {
    for (final list in _orders.values) {
      for (var i = 0; i < list.length; i++) {
        if (list[i].id != orderId) continue;
        final next = list[i].status.next;
        if (next == null) return false;
        list[i] = list[i].withStatus(next, _clock());
        _emit(OrderChangedEvent('ord-${list[i].id}-${next.name}', list[i]));
        _notifyOrder(list[i]);
        return true;
      }
    }
    return false;
  }

  int advanceAllOrders(String sessionId) => [
    for (final order in List.of(_orders[sessionId] ?? const <GuestOrder>[]))
      if (advanceOrder(order.id)) 1,
  ].length;

  /// Simulates the cashier collecting cash after the guest asked for it.
  String? confirmCash(String sessionId) {
    final attempt = _attempts[sessionId];
    if (attempt == null ||
        !attempt.isPending ||
        attempt.method != PaymentMethod.cash) {
      return 'Chưa có yêu cầu tiền mặt đang chờ thu ngân.';
    }
    _confirm(sessionId, attempt);
    return null;
  }

  /// The cashier collects payment at the counter (guests never pay in the app). Needs orders to settle and an open
  /// session; the Bill becomes PAID but the session stays open until it is closed separately.
  String? settleAtCounter(String sessionId) {
    final session = _sessions[sessionId];
    if (session == null) return 'Không tìm thấy phiên bàn.';
    if (session.status != TableSessionStatus.open) {
      return 'Bill đã thanh toán hoặc phiên đã đóng.';
    }
    final bill = _bill(sessionId);
    if (bill.total <= 0) return 'Bàn chưa có món để thanh toán.';
    final existing = _attempts[sessionId];
    final attempt = PaymentAttempt(
      id: existing?.id ?? 'pay-${++_attemptSeq}',
      method: PaymentMethod.cash,
      state: PaymentAttemptState.pending,
      amount: bill.total,
      operationKey: existing?.operationKey ?? 'counter-$sessionId',
      createdAt: _clock(),
    );
    _confirm(sessionId, attempt);
    return null;
  }

  /// Simulates the bank confirming a QR transfer.
  String? confirmQr(String sessionId) {
    final attempt = _attempts[sessionId];
    if (attempt == null ||
        !attempt.isPending ||
        attempt.method != PaymentMethod.qr) {
      return 'Chưa có giao dịch QR đang chờ.';
    }
    _confirm(sessionId, attempt);
    return null;
  }

  void _confirm(String sessionId, PaymentAttempt attempt) {
    final confirmed = attempt.copyWith(state: PaymentAttemptState.confirmed);
    _attempts[sessionId] = confirmed;
    _paidAt[sessionId] = _clock();
    // PAID never closes the session by itself.
    _setSession(
      _sessions[sessionId]!.copyWith(
        status: TableSessionStatus.paid,
        checkoutLocked: true,
      ),
    );
    _emitBill(sessionId, confirmed, 'driver');
  }

  String? failQr(String sessionId) {
    final attempt = _attempts[sessionId];
    if (attempt == null ||
        !attempt.isPending ||
        attempt.method != PaymentMethod.qr) {
      return 'Chưa có giao dịch QR đang chờ.';
    }
    final failed = attempt.copyWith(
      state: PaymentAttemptState.failed,
      message: 'Ngân hàng chưa xác nhận khoản chuyển.',
    );
    _attempts[sessionId] = failed;
    _setSession(_sessions[sessionId]!.copyWith(checkoutLocked: false));
    _emitBill(sessionId, failed, 'driver');
    return null;
  }

  /// Closing needs a PAID bill and every order served; otherwise a reason is returned and nothing changes.
  String? closeSession(String sessionId) {
    final session = _sessions[sessionId];
    if (session == null) return 'Không tìm thấy phiên bàn.';
    final bill = _bill(sessionId);
    if (session.status != TableSessionStatus.paid) {
      return 'Bill chưa thanh toán nên chưa thể đóng phiên.';
    }
    if (bill.unservedItems) {
      return 'Còn món chưa phục vụ nên chưa thể đóng phiên.';
    }
    _setSession(session.copyWith(status: TableSessionStatus.closed));
    _emit(
      NotificationEvent(
        'sess-$sessionId-closed-note',
        CustomerNotification(
          id: 'sess-$sessionId-closed',
          kind: CustomerNotificationKind.order,
          title: 'Phiên bàn ${session.tableCode} đã đóng',
          message: 'Cảm ơn bạn đã dùng bữa. Hẹn gặp lại!',
          createdAt: _clock(),
          sessionId: sessionId,
        ),
      ),
    );
    return null;
  }

  void pushPromo() {
    final n = ++_eventSeq;
    _emit(
      NotificationEvent(
        'promo-push-$n',
        CustomerNotification(
          id: 'promo-push-$n',
          kind: CustomerNotificationKind.promo,
          title: 'Ưu đãi mới (Demo) #$n',
          message: 'Một ưu đãi chung dành cho mọi khách tại các chi nhánh.',
          createdAt: _clock(),
        ),
      ),
    );
  }

  /// Changes a menu price to prove existing orders/bills keep their snapshot prices.
  void setProductPrice(String productId, int price) =>
      _prices[productId] = price;

  /// Re-sends the most recent event, to prove duplicates are harmless.
  void replayLastEvent() {
    final event = _lastEvent;
    if (event != null && !_events.isClosed) _events.add(event);
  }
}
