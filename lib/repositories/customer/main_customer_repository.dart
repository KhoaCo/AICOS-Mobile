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
    required String tenantCode,
    GuestLiveChannelFactory? liveChannel,
    this.liveTiming = const LiveTiming(),
  }) : _tenantCode = tenantCode.trim(),
       _liveChannel = liveChannel ?? SignalRGuestLiveChannel.new;

  final MainBackendClient _client;

  /// Code of the brand in use. It starts as the build's `AICOS_MAIN_TENANT_CODE` (may be empty) and changes with [useBrand].
  String get tenantCode => _tenantCode;
  String _tenantCode;
  final GuestLiveChannelFactory _liveChannel;
  final LiveTiming liveTiming;

  static const notAvailable =
      'Tính năng này chưa khả dụng khi kết nối Backend thật.';
  static const _malformed =
      'Dữ liệu từ máy chủ không đúng định dạng. Vui lòng thử lại sau.';
  static const sessionHeader = 'X-Table-Session';
  static const _qr = '/api/v1/orders/qr';
  static const _auth = '/api/v1/identity/auth';
  static const _customers = '/api/v1/customers/me';

  /// Error code of a [CustomerApiException] raised when the member has to sign in again.
  static const accountExpiredCode = 'auth.expired';

  CustomerCapabilities _capabilities = const CustomerCapabilities.browseOnly();
  var _capabilitiesKnown = false;
  List<CustomerBranch> _knownBranches = const [];

  /// session id → table-session token. Memory only.
  final Map<String, String> _tokens = {};
  final Map<String, TableSession> _sessions = {};

  /// True after signing out until the next scan: that scan is a new guest, not the guest this phone was before.
  var _newGuest = false;

  @override
  bool get isDemo => false;
  @override
  CustomerCapabilities get capabilities => _capabilities;
  @override
  bool get capabilitiesKnown => _capabilitiesKnown;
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
      final previous = _announcedOrders[order.id];
      if (previous == order.status) continue;
      _announcedOrders[order.id] = order.status;
      // A guest has no inbox on the server: tell them here, for a change they watched happen or an order just placed (never for the old
      // orders found when a table with history is scanned). A signed-in member gets the server's inbox instead.
      if (_memberId == null &&
          (previous != null || order.status == GuestOrderStatus.received)) {
        _events.add(
          NotificationEvent(
            'note:${order.id}:${order.status.name}',
            MainCustomerMappers.statusNotification(
              order,
              session,
              DateTime.now(),
            ),
          ),
        );
      }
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
      if (bill.paid && _memberId == null) {
        _events.add(
          NotificationEvent(
            'note:$sessionId:paid',
            MainCustomerMappers.paidNotification(session, DateTime.now()),
          ),
        );
      }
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
      _capabilitiesKnown = true;
    } on MainBackendException catch (e) {
      // A server that has no such endpoint cannot do table ordering (and that is an answer); a network hiccup leaves the last answer in place
      // and the answer unknown, so the context asks again.
      if (e.statusCode == 404) {
        _capabilities = const CustomerCapabilities.browseOnly();
        _capabilitiesKnown = true;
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
      // No brand chosen yet (a build without AICOS_MAIN_TENANT_CODE): the first public brand is used, as the web's shop list does.
      final all = await brands();
      if (all.isEmpty) {
        throw const CustomerApiException('Chưa có thương hiệu nào đang mở.');
      }
      _tenantCode = all.first.code;
    }
    final result = await _branchesOf(tenantCode.trim());
    _knownBranches = result;
    return result;
  }

  // ---- Brands (one account, many brands) ------------------------------------------------------------------------

  List<CustomerBrand>? _brands;

  /// The public brand list, the same `GET /identity/public/brands` the web's shop list reads. Cached for the app session; [fresh] reads again.
  Future<List<CustomerBrand>> brands({bool fresh = false}) async {
    final cached = _brands;
    if (cached != null && !fresh) return cached;
    final json = await _get('/api/v1/identity/public/brands');
    try {
      final list = json is List ? json : jsonObjects(jsonObject(json)['items']);
      final result = <CustomerBrand>[
        for (final raw in list)
          if (raw is Map<String, dynamic> &&
              raw['id'] is String &&
              raw['code'] is String &&
              (raw['code'] as String).trim().isNotEmpty)
            CustomerBrand(
              id: raw['id'] as String,
              code: (raw['code'] as String).trim(),
              name: _text(raw['name']) ?? (raw['code'] as String).trim(),
              description: _text(raw['description']),
              logoUrl: _text(raw['logoUrl']),
            ),
      ];
      _brands = result;
      return result;
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  /// The brand the app is using now, or null before the brand list was read.
  CustomerBrand? get currentBrand {
    for (final b in _brands ?? const <CustomerBrand>[]) {
      if (b.code == tenantCode) return b;
    }
    return null;
  }

  /// Uses [code] from now on: its branches, its menu and, for a signed-in member, the member profile at that brand (the web's
  /// `POST /identity/auth/select-brand`). Returns the member as that brand knows them, or null for a guest.
  Future<CustomerIdentity?> useBrand(String code) async {
    final next = code.trim();
    if (next.isEmpty) return null;
    void switchTo() {
      if (next == tenantCode) return;
      _tenantCode = next;
      _knownBranches = const [];
    }

    if (_refresh == null) {
      switchTo();
      return null;
    }
    // A member switches only once the server gave a token for the new brand: a refusal leaves the app at the old brand, consistently.
    try {
      final branded = jsonObject(
        await _client.requestJson(
          'POST',
          '$_auth/select-brand',
          body: {'refreshToken': _refresh, 'tenantCode': next},
          accessToken: await _memberBearerOrNull(),
        ),
      );
      _store(branded);
      switchTo();
      return await _loadIdentity(jsonObject(branded['user']));
    } on MainBackendException catch (e) {
      throw _accountError(e);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  Future<List<CustomerBranch>> _branchesOf(String code) async {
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
      return result;
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<List<PromoBanner>> banners() async => const [];

  /// UC-54 best sellers of the branch: GET /orders/recommendations (anonymous), the same list the web shows.
  @override
  Future<List<String>> bestSellers({String? branchId}) async {
    if (branchId == null || branchId.isEmpty) return const [];
    final json = await _get(
      '/api/v1/orders/recommendations?branchId=${Uri.encodeQueryComponent(branchId)}&limit=8',
    );
    final list = json is Map<String, dynamic> ? json['bestSellers'] : null;
    return [
      if (list is List)
        for (final item in list)
          if (item is Map<String, dynamic> && item['productId'] is String)
            item['productId'] as String,
    ];
  }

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
          // The token this phone already has: scanning its own table again keeps it the same guest, so it still sees its orders.
          headers: {
            if (!_newGuest && _tokens.isNotEmpty)
              sessionHeader: _tokens.values.last,
          },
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
      if (e.errorCode == 'qr.table_has_guest') {
        return const QrScanFailed(QrFailure.tableHasGuest);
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
      // The token alone says which table, branch and brand it is: the scan answer carries the brand (tenantId), so a QR of another brand
      // opens that brand's branch instead of being refused. The brand is only switched once the guest accepts the table.
      final brand = await _brandById(json['tenantId'] as String?);
      final branch = brand == null || brand.code == tenantCode
          ? await _branchById(branchId)
          : await _branchOfBrand(brand.code, branchId);
      _tokens[sessionId] = json['sessionToken'] as String;
      _newGuest = false;
      _sessions[sessionId] = session;
      return QrScanOk(session, branch, brand: brand);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  Future<CustomerBrand?> _brandById(String? id) async {
    if (id == null || id.isEmpty) return null;
    try {
      for (final fresh in [false, true]) {
        for (final b in await brands(fresh: fresh)) {
          if (b.id == id) return b;
        }
      }
    } on CustomerApiException {
      // The brand list could not be read: the table is treated as one of the brand in use, as before brands were known.
    }
    return null;
  }

  Future<CustomerBranch> _branchOfBrand(String code, String branchId) async {
    final list = await _branchesOf(code);
    return list.firstWhere(
      (b) => b.id == branchId,
      orElse: () => throw const CustomerApiException(
        'Bàn này thuộc chi nhánh chưa mở trên ứng dụng. Vui lòng báo nhân viên.',
      ),
    );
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
    String? promotionCode,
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
        // The voucher the member picked (the web sends the same field); the server checks it again and takes the discount.
        if (promotionCode != null && promotionCode.isNotEmpty)
          'promotionCode': promotionCode,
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
    // A signed-in member always sends their token: the server then shows them only their own cart and orders at the table (and links
    // their orders to them for points). A guest sends only the table token, which names this phone. A member whose session ended is a guest.
    final bearer = await _memberBearerOrNull();
    try {
      return await _client.requestJson(
        method,
        path,
        body: body,
        accessToken: bearer,
        headers: {sessionHeader: token, 'Idempotency-Key': ?idempotencyKey},
      );
    } on MainBackendException catch (e) {
      throw _guestError(e, mayHaveApplied: mayHaveApplied);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
  }

  /// For the table bill adapter ([MainTableBillRepository]): a request of the table session, with its `X-Table-Session` token.
  Future<Object?> tableJson(
    String method,
    String path,
    String sessionId, {
    Map<String, dynamic>? body,
    bool mayHaveApplied = false,
  }) => _guest(
    method,
    path,
    sessionId,
    body: body,
    mayHaveApplied: mayHaveApplied,
  );

  /// A request with the short-lived token the server issued to this table to pay its own orders
  /// (`POST /orders/qr/session/payment-access`). Never a member or Staff credential.
  Future<Object?> tablePaymentJson(
    String method,
    String path,
    String tableToken, {
    Map<String, dynamic>? body,
    bool mayHaveApplied = false,
  }) async {
    try {
      return await _client.requestJson(
        method,
        path,
        body: body,
        accessToken: tableToken,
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
      'qr.table_has_guest' => kTableHasGuestMessage,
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
  Future<IndoorLayout?> indoorLayout(String branchId) async {
    final Object? json;
    try {
      json = await _client.requestJson(
        'GET',
        '/api/v1/tables/public/branches/${Uri.encodeComponent(branchId)}/floor-plan',
      );
    } on MainBackendException catch (e) {
      // A branch with no floor plan answers 404: that is "no map yet", not a failure.
      if (e.statusCode == 404) return null;
      throw CustomerApiException(
        e.statusCode == 401 || e.statusCode == 403
            ? 'Máy chủ chưa cho phép xem bản đồ.'
            : e.message,
      );
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
    try {
      return MainCustomerMappers.indoorLayout(json, branchId);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<SessionBill> requestPayment({
    required String sessionId,
    required PaymentMethod method,
    required String operationKey,
  }) async => _unavailable();
  @override
  Future<SessionBill> cancelPayment(String sessionId) async => _unavailable();
  // ---- Notifications (R6) ---------------------------------------------------------------------------------------

  /// A member's inbox from the server (newest 50). A guest has none: the notifications of the table are made on this phone from the order
  /// changes it sees, so this answers an empty list for a guest instead of an error.
  @override
  Future<List<CustomerNotification>> notifications() async {
    final memberId = _memberId;
    if (memberId == null) return const [];
    final json = await _member(
      'GET',
      '$_customers/notifications?page=1&pageSize=50',
    );
    try {
      return [
        for (final raw in jsonObjects(jsonObject(json)['items']))
          MainCustomerMappers.notification(raw, memberId),
      ];
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<void> markNotificationRead(String id) async {
    if (_memberId == null) throw _signedOut();
    await _member(
      'POST',
      '$_customers/notifications/${Uri.encodeComponent(id)}/read',
    );
  }

  @override
  Future<void> markAllNotificationsRead() async {
    if (_memberId == null) throw _signedOut();
    await _member('POST', '$_customers/notifications/read-all');
  }

  // ---- Member account (R5) ---------------------------------------------------------------------------------------
  // The member's tokens live in memory only: nothing is written to disk and closing the app signs the member out. Customers are not tied to a
  // brand at sign-up, so signing in is two calls (login, then select-brand with this app's brand code) before any member data is read.

  String? _access, _refresh, _memberId;
  DateTime? _accessExpires;
  Future<bool>? _refreshing;

  /// For the pre-order adapter ([MainPickupRepository]): a request with the member's own token, refreshed like every other member call.
  /// Never a Staff credential; without a signed-in member it fails with [accountExpiredCode].
  Future<Object?> memberJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> headers = const {},
    bool mayHaveApplied = false,
  }) => _member(
    method,
    path,
    body: body,
    headers: headers,
    mayHaveApplied: mayHaveApplied,
  );

  /// The branch name the app already loaded, or null (the pre-order shows "Chi nhánh" rather than an invented name).
  String? knownBranchName(String id) {
    for (final b in _knownBranches) {
      if (b.id == id) return b.name;
    }
    return null;
  }

  CustomerApiException _signedOut() => const CustomerApiException(
    'Bạn chưa đăng nhập. Hãy đăng nhập để xem thông tin này.',
    code: accountExpiredCode,
  );

  void _clearAuth() {
    _access = _refresh = _memberId = _accessExpires = null;
  }

  void _store(JsonObject auth) {
    _access = auth['accessToken'] as String;
    _refresh = auth['refreshToken'] as String;
    _accessExpires = DateTime.tryParse(
      (auth['accessTokenExpiresAtUtc'] as String?) ?? '',
    )?.toLocal();
    _memberId = jsonObject(auth['user'])['id'] as String;
  }

  static CustomerApiException _accountError(MainBackendException e) {
    final message = switch (e.errorCode) {
      'auth.invalid_credentials' => 'Email hoặc mật khẩu chưa đúng.',
      'account.temporarily_locked' =>
        'Tài khoản tạm khóa do nhập sai nhiều lần. Hãy thử lại sau ít phút.',
      'account.locked' => 'Tài khoản đã bị khóa. Hãy liên hệ nhân viên.',
      'auth.email_not_verified' =>
        'Email chưa được xác minh. Hãy xác minh email rồi đăng nhập lại.',
      'tenant.suspended' ||
      'tenant.pending_approval' ||
      'tenant.awaiting_payment' ||
      'tenant.rejected' ||
      'tenant.deleted' => 'Thương hiệu hiện chưa hoạt động.',
      'auth.customer_only' =>
        'Đây không phải tài khoản khách hàng. Hãy dùng tài khoản thành viên.',
      'auth.phone_invalid_token' =>
        'Chưa xác minh được số điện thoại. Hãy gửi lại mã OTP.',
      'auth.phone_not_configured' =>
        'Máy chủ chưa bật đăng nhập bằng số điện thoại.',
      'auth.phone_not_allowed' =>
        'Số điện thoại này không dùng để đăng nhập được. Hãy liên hệ nhân viên.',
      'auth.google_invalid_token' =>
        'Chưa xác minh được tài khoản Google. Hãy thử lại.',
      'auth.google_email_unverified' =>
        'Email của tài khoản Google chưa được xác minh.',
      'auth.google_not_configured' => 'Máy chủ chưa bật đăng nhập bằng Google.',
      'auth.google_not_allowed' =>
        'Tài khoản Google này không dùng để đăng nhập khách hàng được.',
      _ => switch (e.statusCode) {
        400 || 422 => 'Thông tin chưa hợp lệ. Hãy kiểm tra lại.',
        401 => 'Email hoặc mật khẩu chưa đúng.',
        _ => e.message,
      },
    };
    return CustomerApiException(message, code: e.errorCode);
  }

  static CustomerApiException _registerError(MainBackendException e) {
    final message = switch (e.errorCode) {
      'user.duplicate_email' =>
        'Email này đã có tài khoản. Hãy đăng nhập hoặc dùng email khác.',
      'auth.email_send_failed' =>
        'Chưa gửi được email xác minh. Hãy thử lại sau.',
      _ when e.statusCode == 429 =>
        'Bạn thao tác quá nhanh. Hãy đợi một lát rồi thử lại.',
      _ when e.statusCode == 400 || e.statusCode == 422 =>
        'Thông tin đăng ký chưa hợp lệ. Mật khẩu cần từ 8 ký tự, có chữ cái và chữ số.',
      _ => null,
    };
    return message == null
        ? _accountError(e)
        : CustomerApiException(message, code: e.errorCode);
  }

  /// Errors of the code step: a wrong, expired or used-up code all read the same, as on the web.
  static CustomerApiException _verifyError(MainBackendException e) {
    final message = switch (e.errorCode) {
      'auth.verification_code_invalid' =>
        'Mã xác thực không đúng hoặc đã hết hạn. Hãy kiểm tra lại hoặc gửi lại mã.',
      'auth.email_send_failed' =>
        'Chưa gửi được email xác minh. Hãy thử lại sau.',
      _ when e.statusCode == 429 =>
        'Bạn thao tác quá nhanh. Hãy đợi một lát rồi thử lại.',
      _ when e.statusCode == 400 || e.statusCode == 422 =>
        'Mã xác thực gồm 6 chữ số. Hãy nhập lại.',
      _ => null,
    };
    return message == null
        ? _accountError(e)
        : CustomerApiException(message, code: e.errorCode);
  }

  Future<void> _revoke(String? refreshToken) async {
    if (refreshToken == null) return;
    try {
      await _client.requestJson(
        'POST',
        '$_auth/logout',
        body: {'refreshToken': refreshToken},
      );
    } catch (_) {
      // The member is signed out on this device either way; an unreachable server must not keep them signed in.
    }
  }

  @override
  Future<CustomerIdentity> login(String email, String password) async {
    final address = email.trim();
    if (address.isEmpty || password.isEmpty) {
      throw const CustomerApiException('Nhập email và mật khẩu.');
    }
    return _signIn(
      () => _client.requestJson(
        'POST',
        '$_auth/login',
        body: {'login': address, 'password': password},
      ),
    );
  }

  /// Signs in (or creates the account of) the customer whose number Firebase verified with an SMS code: `POST /identity/auth/phone` with
  /// the Firebase ID token, then enters the brand in use like [login] does.
  Future<CustomerIdentity> loginWithPhone(
    String idToken, {
    String? fullName,
  }) async {
    final name = fullName?.trim();
    return _signIn(
      () => _client.requestJson(
        'POST',
        '$_auth/phone',
        body: {
          'idToken': idToken,
          if (name != null && name.isNotEmpty) 'fullName': name,
        },
      ),
    );
  }

  /// Signs in (or creates the account of) the customer with a Google ID token: the web's `POST /identity/auth/google`, then enters
  /// the brand in use like [login] does.
  Future<CustomerIdentity> loginWithGoogle(String idToken) => _signIn(
    () => _client.requestJson(
      'POST',
      '$_auth/google',
      body: {'idToken': idToken},
    ),
  );

  /// Step 1 of the sign-up, the web's `POST /identity/auth/register`: the account waits for the code that was just mailed (202). The member
  /// is signed in only by [verifyRegistration].
  Future<SignUpPending> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final name = fullName.trim(), address = email.trim();
    if (name.isEmpty || address.isEmpty || password.isEmpty) {
      throw const CustomerApiException('Nhập họ tên, email và mật khẩu.');
    }
    return _pending(
      address,
      () => _client.requestJson(
        'POST',
        '$_auth/register',
        body: {
          'fullName': name,
          'email': address,
          'password': password,
          'confirmPassword': password,
        },
      ),
    );
  }

  /// Asks for another code (the Backend holds it back until the resend delay has passed and answers how long that is).
  Future<SignUpPending> resendRegistration(String email) {
    final address = email.trim();
    return _pending(
      address,
      () => _client.requestJson(
        'POST',
        '$_auth/register/resend',
        body: {'email': address},
      ),
    );
  }

  /// Step 2: the emailed code activates the account and signs the member in; then the brand in use is entered like [login] does.
  Future<CustomerIdentity> verifyRegistration(String email, String code) {
    final address = email.trim(), digits = code.trim();
    if (digits.isEmpty) {
      throw const CustomerApiException('Nhập mã xác thực đã gửi qua email.');
    }
    return _signIn(
      () => _client.requestJson(
        'POST',
        '$_auth/register/verify',
        body: {'email': address, 'code': digits},
      ),
      verifying: true,
    );
  }

  /// Step 1 of "Quên mật khẩu": the Backend answers the same whether or not the email has an account.
  Future<void> requestPasswordReset(String email) async {
    final address = email.trim();
    if (address.isEmpty || !address.contains('@')) {
      throw const CustomerApiException('Nhập email đã đăng ký.');
    }
    try {
      await _client.requestJson(
        'POST',
        '$_auth/forgot-password',
        body: {'email': address},
      );
    } on MainBackendException catch (e) {
      throw _resetError(e);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
  }

  /// Step 2: the emailed code and the new password. Every old session of the account is signed out by the Backend.
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _client.requestJson(
        'POST',
        '$_auth/reset-password',
        body: {
          'email': email.trim(),
          'code': code.trim(),
          'newPassword': newPassword,
          'confirmNewPassword': newPassword,
        },
      );
    } on MainBackendException catch (e) {
      throw _resetError(e);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
  }

  static CustomerApiException _resetError(MainBackendException e) {
    final message = switch (e.errorCode) {
      'auth.reset_code_invalid' =>
        'Mã xác thực không đúng hoặc đã hết hạn. Hãy kiểm tra lại hoặc gửi lại mã.',
      _ when e.statusCode == 429 =>
        'Bạn thao tác quá nhanh. Hãy đợi một lát rồi thử lại.',
      _ when e.statusCode == 400 || e.statusCode == 422 =>
        'Thông tin chưa hợp lệ. Mật khẩu cần từ 8 ký tự, có chữ cái và chữ số.',
      _ => null,
    };
    return message == null
        ? _accountError(e)
        : CustomerApiException(message, code: e.errorCode);
  }

  Future<SignUpPending> _pending(
    String address,
    Future<Object?> Function() send,
  ) async {
    try {
      return SignUpPending.fromJson(jsonObject(await send()), address);
    } on MainBackendException catch (e) {
      throw _registerError(e);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  /// Login or register answer → the member at the brand in use (`select-brand`). Anything that fails ends the session it opened.
  Future<CustomerIdentity> _signIn(
    Future<Object?> Function() authenticate, {
    bool verifying = false,
  }) async {
    String? refreshToken;
    try {
      if (tenantCode.isEmpty) await branches();
      final first = jsonObject(await authenticate());
      if (first['accessToken'] is! String) {
        throw const CustomerApiException(_malformed);
      }
      refreshToken = first['refreshToken'] as String;
      final user = jsonObject(first['user']);
      if (user['role'] != 'Customer') {
        // A staff account must never become a guest identity: end the session it just opened and say why.
        await _revoke(refreshToken);
        throw const CustomerApiException(
          'Đây là tài khoản nhân viên. Hãy đăng nhập khách hàng bằng tài khoản thành viên.',
        );
      }
      final branded = jsonObject(
        await _client.requestJson(
          'POST',
          '$_auth/select-brand',
          body: {'refreshToken': refreshToken, 'tenantCode': tenantCode.trim()},
          accessToken: first['accessToken'] as String,
        ),
      );
      _store(branded);
      // A member is never the guest this phone was before: the next scan starts fresh, and the guest's orders stay the cashier's.
      _newGuest = true;
      return await _loadIdentity(jsonObject(branded['user']));
    } on MainBackendException catch (e) {
      await _revoke(refreshToken);
      throw verifying ? _verifyError(e) : _accountError(e);
    } on AuthenticationException catch (e) {
      await _revoke(refreshToken);
      throw CustomerApiException(e.message);
    } on FormatException {
      await _revoke(refreshToken);
      throw const CustomerApiException(_malformed);
    } on TypeError {
      await _revoke(refreshToken);
      throw const CustomerApiException(_malformed);
    }
  }

  /// Who is signed in plus tier and points. When only the customer service is unreachable the member is still signed in, with the tier and
  /// points marked unknown instead of shown as zero.
  Future<CustomerIdentity> _loadIdentity(JsonObject user) async {
    JsonObject? profile;
    try {
      profile = jsonObject(await _member('GET', _customers));
    } on CustomerApiException catch (e) {
      if (e.code == accountExpiredCode) rethrow;
    } on FormatException {
      profile = null;
    } on TypeError {
      profile = null;
    }
    return MainCustomerMappers.identity(user, profile);
  }

  /// A call with the member's token. A 401 means the access token expired: one refresh, one retry; a refused refresh ends the session.
  Future<Object?> _member(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> headers = const {},
    bool mayHaveApplied = false,
  }) async {
    if (_access == null) throw _signedOut();
    // A request that may already have been applied (placing an order) that ends without a clear answer is an unknown outcome.
    CustomerApiException failed(MainBackendException e) {
      final error = _accountError(e);
      final unknown =
          mayHaveApplied && (e.statusCode == null || e.statusCode! >= 500);
      return unknown
          ? CustomerApiException(
              error.message,
              code: error.code,
              outcomeUnknown: true,
            )
          : error;
    }

    try {
      return await _client.requestJson(
        method,
        path,
        body: body,
        accessToken: _access,
        headers: headers,
      );
    } on MainBackendException catch (e) {
      if (e.statusCode != 401) throw failed(e);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
    if (!await _refreshTokens()) throw _lostSession();
    try {
      return await _client.requestJson(
        method,
        path,
        body: body,
        accessToken: _access,
        headers: headers,
      );
    } on MainBackendException catch (e) {
      throw e.statusCode == 401 ? _lostSession() : failed(e);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
  }

  CustomerApiException _lostSession() {
    _clearAuth();
    if (!_events.isClosed) {
      _events.add(AccountExpiredEvent('account-expired:${++_eventSeq}'));
    }
    return const CustomerApiException(
      'Phiên đăng nhập đã hết hạn. Hãy đăng nhập lại.',
      code: accountExpiredCode,
    );
  }

  /// One refresh at a time. True: new tokens are stored. False: the server refused the refresh token. Unreachable server: throws and keeps
  /// the session for the next try.
  Future<bool> _refreshTokens() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final token = _refresh;
    if (token == null) return false;
    try {
      _store(
        jsonObject(
          await _client.requestJson(
            'POST',
            '$_auth/refresh',
            body: {'refreshToken': token},
          ),
        ),
      );
      return true;
    } on MainBackendException catch (e) {
      final status = e.statusCode;
      if (status != null && status < 500) return false;
      throw CustomerApiException(e.message);
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    } on FormatException {
      return false;
    } on TypeError {
      return false;
    }
  }

  /// Public alias for Smart Barista / AI chat (optional Bearer). Null when guest or session ended.
  Future<String?> memberAccessToken() => _memberBearerOrNull();

  /// The member's token for the checkout, refreshed first when it is about to expire; null when nobody is signed in or the session ended.
  Future<String?> _memberBearerOrNull() async {
    if (_access == null) return null;
    final expires = _accessExpires;
    if (expires != null &&
        expires.isBefore(DateTime.now().add(const Duration(seconds: 30)))) {
      try {
        if (!await _refreshTokens()) {
          _lostSession();
          return null;
        }
      } on CustomerApiException {
        return _access;
      }
    }
    return _access;
  }

  void _requireMember(String customerId) {
    if (_memberId == null || _memberId != customerId) throw _signedOut();
  }

  @override
  Future<void> logout() async {
    final token = _refresh;
    _clearAuth();
    // After signing out the phone is a new guest: its next scan must not take back the guest it was before.
    _newGuest = true;
    await _revoke(token);
  }

  @override
  Future<CustomerIdentity> refreshIdentity(CustomerIdentity current) async {
    _requireMember(current.id);
    try {
      final profile = jsonObject(await _member('GET', _customers));
      return MainCustomerMappers.identity({
        'id': current.id,
        'fullName': current.displayName,
        'email': current.email,
      }, profile);
    } on CustomerApiException catch (e) {
      if (e.code == accountExpiredCode) rethrow;
      return current;
    } on FormatException {
      return current;
    } on TypeError {
      return current;
    }
  }

  @override
  Future<CustomerIdentity> updateProfile(
    CustomerIdentity current, {
    String? name,
    String? phone,
    DateTime? birthday,
  }) async {
    _requireMember(current.id);
    String? date(DateTime? d) => d == null
        ? null
        : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final newPhone = (phone ?? current.phone).trim();
    final json = await _member(
      'PUT',
      _customers,
      body: {
        'fullName': (name ?? current.displayName).trim(),
        'phone': newPhone.isEmpty ? null : newPhone,
        'birthday': date(birthday ?? current.birthday),
      },
    );
    try {
      return MainCustomerMappers.identity({
        'id': current.id,
        'fullName': current.displayName,
        'email': current.email,
      }, jsonObject(json));
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<List<CustomerVoucher>> vouchers(String customerId) async {
    _requireMember(customerId);
    final json = await _member(
      'GET',
      '$_customers/vouchers?status=Active&pageSize=50',
    );
    try {
      final now = DateTime.now();
      return [
        for (final raw in jsonObjects(jsonObject(json)['items']))
          ?MainCustomerMappers.voucher(raw, now),
      ];
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<List<CustomerPastOrder>> history(String customerId) async {
    _requireMember(customerId);
    final json = await _member('GET', '/api/v1/orders/mine?limit=30');
    final names = {for (final b in _knownBranches) b.id: b.name};
    try {
      return [
        for (final raw in jsonObjects(json))
          ?MainCustomerMappers.pastOrder(
            raw,
            (id) => names[id] ?? 'Chưa cập nhật',
          ),
      ];
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<List<CustomerLiveOrder>> liveOrders(String customerId) async {
    _requireMember(customerId);
    final json = await _member('GET', '/api/v1/orders/mine?limit=20');
    final names = {for (final b in _knownBranches) b.id: b.name};
    try {
      return [
        for (final raw in jsonObjects(json))
          ?MainCustomerMappers.liveOrder(
            raw,
            (id) => names[id] ?? 'Chưa cập nhật',
          ),
      ];
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  /// The Backend has no suggestion service: nothing is suggested (and nothing is invented).
  @override
  Future<List<String>> suggestedProductIds(String customerId) async => const [];
}
