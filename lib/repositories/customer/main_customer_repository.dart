import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../models/authentication_models.dart';
import '../../models/main_operations.dart';
import '../../services/customer/guest_live_channel.dart';
import '../../services/main_backend_client.dart';
import '../main_branch_menu_parser.dart';
import '../product_catalog_repository.dart';
import 'customer_repository.dart';
import 'main_customer_mappers.dart';
import 'table_qr_content.dart';

/// Guest/Customer repository for the real Backend.
///
/// - **R1, public and anonymous:** branches (`GET /api/v1/identity/branches/active`) and the public menu
///   (`GET /api/v1/menu/public/branches/{id}/menu`).
/// - **R2/R3, ordering at the table:** scan the table QR (`POST /orders/qr/scan`), the shared cart of the table, an idempotent checkout
///   (`Idempotency-Key`, `cartVersion`), lookup of an order by its key and the bill of the session. Every call after the scan carries the
///   table-session token in `X-Table-Session`; it is kept **in memory only** (never written to disk, never logged), so a restart means a new scan.
///
/// Ordering is offered only when `GET /orders/qr/capabilities` says the server has every guarantee the app relies on (idempotent checkout,
/// cart version, order lookup by key, absolute cart upsert) **and** that a table order goes to the bar without waiting for payment
/// (`guestBillLater`): the guest cannot pay in the app, so without it an order would wait for ever.
/// Everything else (payment, bill request, notifications, login, map) stays unwired and fails with a clear "not available" error.
/// It uses its own [MainBackendClient], never the Staff credentials.
///
/// **R4, live updates:** once a table is scanned, [watchSession] follows it. The SignalR hub (`/hubs/orders?sessionToken=`) only says "something
/// changed"; the app then reads the bill again through REST and emits [events] (order status, session state, paid). While the channel is down the
/// bill is read every few seconds, so the guest's screen follows the table either way.
class MainCustomerRepository implements CustomerRepository {
  MainCustomerRepository(
    this._client, {
    required this.tenantCode,
    GuestLiveChannelFactory? liveChannel,
    this.liveTiming = const LiveTiming(),
  }) : _liveChannel = liveChannel ?? SignalRGuestLiveChannel.new;

  final MainBackendClient _client;
  final String tenantCode;
  final GuestLiveChannelFactory _liveChannel;
  final LiveTiming liveTiming;

  static const notAvailable =
      'Tính năng này chưa khả dụng khi kết nối Backend thật.';
  static const _malformed =
      'Dữ liệu từ máy chủ không đúng định dạng. Vui lòng thử lại sau.';
  static const sessionHeader = 'X-Table-Session';
  static const _qr = '/api/v1/orders/qr';

  CustomerCapabilities _capabilities = const CustomerCapabilities.browseOnly();
  List<CustomerBranch> _knownBranches = const [];

  /// session id → table-session token. Memory only.
  final Map<String, String> _tokens = {};
  final Map<String, TableSession> _sessions = {};

  @override
  bool get isDemo => false;
  @override
  CustomerCapabilities get capabilities => _capabilities;
  final _events = StreamController<CustomerEvent>.broadcast();
  @override
  Stream<CustomerEvent> get events => _events.stream;

  final _liveStatus = ValueNotifier<LiveStatus>(LiveStatus.off);
  @override
  ValueListenable<LiveStatus> get liveStatus => _liveStatus;

  GuestLiveWatcher? _watcher;
  String? _watchedId;

  // What was already announced, so a repeated read never repeats an event, and every event id is unique (the consumers drop repeated ids).
  final Map<String, GuestOrderStatus> _announcedOrders = {};
  final Map<String, String> _announcedSession = {};
  final Map<String, bool> _announcedPaid = {};
  var _eventSeq = 0;

  @override
  void watchSession(String? sessionId) {
    if (sessionId == _watchedId && (sessionId == null || _watcher != null)) {
      return;
    }
    final old = _watcher;
    _watcher = null;
    _watchedId = sessionId;
    if (old != null) unawaited(old.stop());
    final token = sessionId == null ? null : _tokens[sessionId];
    if (sessionId == null || token == null) {
      _liveStatus.value = LiveStatus.off;
      return;
    }
    final hubUrl = _client.baseUrl.resolve(
      '/hubs/orders?sessionToken=${Uri.encodeQueryComponent(token)}',
    );
    _watcher = GuestLiveWatcher(
      createChannel: (handlers) => _liveChannel(hubUrl, handlers),
      resync: () => _resync(sessionId),
      status: _liveStatus,
      timing: liveTiming,
    )..start();
  }

  /// Reads the bill once and announces what changed since the last time. Throws on a failed read (the watcher keeps the last state).
  Future<void> _resync(String sessionId) async {
    final known = _sessions[sessionId];
    if (known == null) return;
    final json = await _guest('GET', '$_qr/session/bill', sessionId);
    final SessionBill bill;
    final TableSession session;
    try {
      bill = MainCustomerMappers.bill(json);
      session = MainCustomerMappers.session(known, json);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
    if (sessionId != _watchedId || _events.isClosed) return;
    _sessions[sessionId] = session;
    for (final order in bill.orders) {
      if (_announcedOrders[order.id] == order.status) continue;
      _announcedOrders[order.id] = order.status;
      _events.add(
        OrderChangedEvent(
          '${order.id}:${order.status.name}:${++_eventSeq}',
          order,
        ),
      );
    }
    final signature = '${session.status.name}:${session.checkoutLocked}';
    if (_announcedSession[sessionId] != signature) {
      _announcedSession[sessionId] = signature;
      _events.add(
        SessionChangedEvent('$sessionId:$signature:${++_eventSeq}', session),
      );
    }
    if (_announcedPaid[sessionId] != bill.paid) {
      _announcedPaid[sessionId] = bill.paid;
      if (bill.paid) {
        _events.add(
          PaymentChangedEvent('$sessionId:paid:${++_eventSeq}', bill),
        );
      }
    }
  }

  Never _unavailable() => throw const CustomerApiException(notAvailable);

  // ---- What the server can do -----------------------------------------------------------------------------------

  @override
  Future<void> refreshCapabilities() async {
    try {
      final json = jsonObject(
        await _client.requestJson('GET', '$_qr/capabilities'),
      );
      bool on(String key) => json[key] == true;
      final complete =
          on('idempotentCheckout') &&
          on('cartVersion') &&
          on('orderByKey') &&
          on('cartUpsert') &&
          on('guestBillLater');
      _capabilities = complete
          ? const CustomerCapabilities.tableOrdering()
          : const CustomerCapabilities.browseOnly();
    } on MainBackendException catch (e) {
      // A server that has no such endpoint cannot do table ordering; a network hiccup leaves the last answer in place.
      if (e.statusCode == 404) {
        _capabilities = const CustomerCapabilities.browseOnly();
      }
    } on AuthenticationException {
      // keep
    } on FormatException {
      // keep
    } on TypeError {
      // keep
    }
  }

  // ---- Public browse ------------------------------------------------------------------------------------------

  @override
  Future<List<CustomerBranch>> branches() async {
    final code = tenantCode.trim();
    if (code.isEmpty) {
      throw const CustomerApiException(
        'Chưa cấu hình mã thương hiệu (AICOS_MAIN_TENANT_CODE).',
      );
    }
    final json = await _get(
      '/api/v1/identity/branches/active?tenantCode=${Uri.encodeQueryComponent(code)}',
    );
    try {
      if (json is! List) throw const FormatException();
      final seen = <String>{};
      final result = <CustomerBranch>[];
      for (final item in json) {
        final map = item as Map<String, dynamic>;
        final id = map['id'] as String;
        final name = (map['name'] as String).trim();
        if (id.isEmpty || name.isEmpty) continue;
        // The endpoint lists active branches only; anything else is skipped rather than shown.
        if (map['status'] != 'Active') continue;
        if (!seen.add(id)) throw const FormatException();
        result.add(
          CustomerBranch(
            id: id,
            name: name,
            address: _text(map['address']),
            phone: _text(map['phone']),
            hours: formatHours(map['openingTime'], map['closingTime']),
          ),
        );
      }
      _knownBranches = result;
      return result;
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<List<PromoBanner>> banners() async => const [];

  @override
  Future<ProductCatalogData> catalog({String? branchId}) async {
    if (branchId == null || branchId.isEmpty) {
      throw const CustomerApiException('Hãy chọn chi nhánh để xem thực đơn.');
    }
    final json = await _get(
      '/api/v1/menu/public/branches/${Uri.encodeComponent(branchId)}/menu',
    );
    try {
      return parseBranchMenu(json as Map<String, dynamic>, branchId);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  Future<Object?> _get(String path) async {
    try {
      return await _client.requestJson('GET', path);
    } on MainBackendException catch (e) {
      // Public endpoints: the Staff wording about accounts/passwords would be wrong here.
      throw CustomerApiException(switch (e.statusCode) {
        401 || 403 => 'Máy chủ chưa cho phép xem thông tin này.',
        404 =>
          'Không tìm thấy dữ liệu (thương hiệu hoặc chi nhánh không tồn tại).',
        _ => e.message,
      });
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
  }

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// `07:00:00` + `22:30:00` → `07:00 – 22:30`. A missing side is described honestly, both missing → null.
  static String? formatHours(Object? opening, Object? closing) {
    String? hm(Object? value) {
      if (value is! String) return null;
      final match = RegExp(r'^(\d{2}):(\d{2})').firstMatch(value);
      return match == null ? null : '${match[1]}:${match[2]}';
    }

    final open = hm(opening), close = hm(closing);
    if (open != null && close != null) return '$open – $close';
    if (open != null) return 'Mở cửa từ $open';
    if (close != null) return 'Đóng cửa lúc $close';
    return null;
  }

  // ---- Table session (R2) --------------------------------------------------------------------------------------

  @override
  Future<QrScanResult> resolveQr(String code) async {
    final token = TableQrContent.parse(code);
    if (token == null) return const QrScanFailed(QrFailure.invalidFormat);
    final Map<String, dynamic> json;
    try {
      json = jsonObject(
        await _client.requestJson(
          'POST',
          '$_qr/scan',
          body: {'qrToken': token},
        ),
      );
    } on MainBackendException catch (e) {
      // Scanning joins the open session of the table or opens it: repeating it is harmless, so nothing here is "unknown".
      if (e.statusCode == 404 || e.statusCode == 400) {
        return const QrScanFailed(QrFailure.invalidFormat);
      }
      if (e.errorCode == 'qr.ordering_closed') {
        return const QrScanFailed(QrFailure.orderingClosed);
      }
      throw _guestError(e);
    }
    try {
      final sessionId = json['sessionId'] as String;
      final branchId = json['branchId'] as String;
      final session = TableSession(
        id: sessionId,
        branchId: branchId,
        tableCode: (json['tableCode'] as String).trim(),
        floorId: '',
        floorLabel: ((json['areaName'] as String?) ?? '').trim(),
        zoneLabel: '',
      );
      final branch = await _branchById(branchId);
      _tokens[sessionId] = json['sessionToken'] as String;
      _sessions[sessionId] = session;
      return QrScanOk(session, branch);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  Future<CustomerBranch> _branchById(String id) async {
    for (final branch in _knownBranches) {
      if (branch.id == id) return branch;
    }
    final fresh = await branches();
    return fresh.firstWhere(
      (b) => b.id == id,
      orElse: () => throw const CustomerApiException(
        'Bàn này thuộc chi nhánh chưa mở trên ứng dụng. Vui lòng báo nhân viên.',
      ),
    );
  }

  /// The table-session token of [sessionId], or an error that tells the guest to scan again.
  String _token(String sessionId) =>
      _tokens[sessionId] ??
      (throw const CustomerApiException(
        'Phiên bàn không còn trên máy này. Hãy quét lại mã QR trên bàn.',
        code: 'qr.session_invalid',
      ));

  @override
  Future<TableSession> refreshSession(String sessionId) async {
    final known = _sessions[sessionId];
    if (known == null) {
      throw const CustomerApiException(
        'Phiên bàn không còn trên máy này. Hãy quét lại mã QR trên bàn.',
        code: 'qr.session_invalid',
      );
    }
    final json = await _guest('GET', '$_qr/session/bill', sessionId);
    try {
      final fresh = MainCustomerMappers.session(known, json);
      _sessions[sessionId] = fresh;
      return fresh;
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  // ---- Shared cart (R3) ----------------------------------------------------------------------------------------

  @override
  Future<SharedCart> sharedCart(String sessionId) async =>
      _cart(await _guest('GET', '$_qr/cart', sessionId));

  @override
  Future<SharedCart> upsertSharedCartLine({
    required String sessionId,
    required String productId,
    required int quantity,
    String note = '',
    List<String> optionIds = const [],
  }) async => _cart(
    await _guest(
      'PUT',
      '$_qr/cart/items',
      sessionId,
      body: {
        'productId': productId,
        'quantity': quantity,
        if (note.trim().isNotEmpty) 'note': note.trim(),
        if (optionIds.isNotEmpty) 'optionIds': optionIds,
      },
    ),
  );

  @override
  Future<SharedCart> setSharedCartQuantity({
    required String sessionId,
    required String lineId,
    required int quantity,
  }) async => _cart(
    await _guest(
      'PUT',
      '$_qr/cart/items/${Uri.encodeComponent(lineId)}',
      sessionId,
      body: {'quantity': quantity},
    ),
  );

  SharedCart _cart(Object? json) {
    try {
      return MainCustomerMappers.cart(json);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  // ---- Checkout, lookup by key, bill (R3) ---------------------------------------------------------------------

  @override
  Future<GuestOrder> submitOrder({
    required TableSession session,
    required String operationKey,
    required List<GuestOrderLine> lines,
    String note = '',
    String? cartVersion,
  }) async {
    // [lines] only describe what the guest saw: the server takes the cart of the table itself.
    final json = await _guest(
      'POST',
      '$_qr/checkout',
      session.id,
      body: {
        if (note.trim().isNotEmpty) 'note': note.trim(),
        if (cartVersion != null && cartVersion.isNotEmpty)
          'cartVersion': cartVersion,
      },
      idempotencyKey: operationKey,
      mayHaveApplied: true,
    );
    return _orderOf(json, session.id, operationKey);
  }

  @override
  Future<GuestOrder?> findOrderByKey(String sessionId, String key) async {
    try {
      final json = await _guest(
        'GET',
        '$_qr/orders/by-key/${Uri.encodeComponent(key)}',
        sessionId,
      );
      return _orderOf(json, sessionId, key);
    } on CustomerApiException catch (e) {
      if (e.code == 'qr.operation_not_found') return null;
      if (e.code == 'qr.operation_pending') {
        throw const CustomerApiException(
          'Đơn đang được xử lý. Vui lòng thử lại sau vài giây.',
          outcomeUnknown: true,
          code: 'qr.operation_pending',
        );
      }
      rethrow;
    }
  }

  Future<GuestOrder> _orderOf(
    Object? json,
    String sessionId,
    String operationKey,
  ) async {
    try {
      var round = 1;
      final id = jsonObject(json)['id'] as String;
      try {
        // Best effort: the position of this order among the orders of the table. Never a reason to fail the order.
        final current = await bill(sessionId);
        final index = current.orders.indexWhere((o) => o.id == id);
        if (index >= 0) round = current.orders[index].round;
      } on CustomerApiException {
        // keep 1
      }
      return MainCustomerMappers.order(
        json,
        sessionId: sessionId,
        round: round,
        operationKey: operationKey,
      );
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<SessionBill> bill(String sessionId) async {
    final json = await _guest('GET', '$_qr/session/bill', sessionId);
    try {
      return MainCustomerMappers.bill(json);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  // ---- One place for every call that carries the table-session token ------------------------------------------

  Future<Object?> _guest(
    String method,
    String path,
    String sessionId, {
    Map<String, dynamic>? body,
    String? idempotencyKey,
    bool mayHaveApplied = false,
  }) async {
    final token = _token(sessionId);
    try {
      return await _client.requestJson(
        method,
        path,
        body: body,
        headers: {sessionHeader: token, 'Idempotency-Key': ?idempotencyKey},
      );
    } on MainBackendException catch (e) {
      throw _guestError(e, mayHaveApplied: mayHaveApplied);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
  }

  /// Backend error → one clear message, decided from the stable `errorCode`, never from the raw body. A request that may already have
  /// been applied (a checkout) that ends without a clear answer (no connection, timeout, 5xx) is reported as an **unknown outcome**.
  static CustomerApiException _guestError(
    MainBackendException e, {
    bool mayHaveApplied = false,
  }) {
    final status = e.statusCode;
    final code = e.errorCode;
    final unknown = mayHaveApplied && (status == null || status >= 500);
    final message = switch (code) {
      'qr.session_invalid' =>
        'Phiên bàn không còn hiệu lực. Hãy quét lại mã QR trên bàn.',
      'qr.session_closed' || 'qr.session_changed' =>
        'Phiên của bàn đã đóng hoặc đã đổi. Hãy quét lại mã QR trên bàn.',
      'qr.session_already_settled' =>
        'Bàn này đã thanh toán nên chưa thể gọi thêm món. Hãy nhờ nhân viên mở lại bàn.',
      'billing.session_frozen' || 'order.cancel_pending' =>
        'Bàn đang trong bước thanh toán nên chưa nhận thêm món.',
      'qr.cart_changed' =>
        'Giỏ hàng của bàn vừa thay đổi. Vui lòng xem lại rồi đặt món.',
      'qr.cart_empty' =>
        'Giỏ hàng trống hoặc đơn vừa được gửi. Hãy kiểm tra mục Đơn hàng.',
      'qr.cart_has_problems' || 'qr.item_unavailable' =>
        'Có món hiện không còn bán ở chi nhánh. Vui lòng bỏ món đó khỏi giỏ.',
      'qr.cart_full' => 'Giỏ hàng đã đủ số món khác nhau tối đa.',
      'qr.request_key_conflict' =>
        'Yêu cầu này đã được dùng cho một đơn khác. Hãy kiểm tra giỏ rồi thử lại.',
      'qr.operation_pending' =>
        'Đơn đang được xử lý. Vui lòng thử lại sau vài giây.',
      'voucher.sign_in_required' => 'Cần đăng nhập để dùng mã giảm giá.',
      _ when status == 429 => 'Quá nhiều yêu cầu. Vui lòng thử lại sau.',
      _ => e.message,
    };
    return CustomerApiException(message, outcomeUnknown: unknown, code: code);
  }

  // ---- Not wired --------------------------------------------------------------------------------------------------

  @override
  Future<IndoorLayout?> indoorLayout(String branchId) async => _unavailable();
  @override
  Future<SessionBill> requestPayment({
    required String sessionId,
    required PaymentMethod method,
    required String operationKey,
  }) async => _unavailable();
  @override
  Future<SessionBill> cancelPayment(String sessionId) async => _unavailable();
  @override
  Future<List<CustomerNotification>> notifications() async => _unavailable();
  @override
  Future<CustomerIdentity> login(String email, String password) async =>
      _unavailable();
  @override
  Future<List<CustomerVoucher>> vouchers(String customerId) async =>
      _unavailable();
  @override
  Future<List<CustomerPastOrder>> history(String customerId) async =>
      _unavailable();
  @override
  Future<List<String>> suggestedProductIds(String customerId) async =>
      _unavailable();
}
