import 'main_table_transfer_repository.dart';
import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/main_customer_lookup.dart';
import '../models/main_takeaway_summary.dart';
import '../models/main_kitchen_stickers.dart';
import '../models/main_settlement.dart';
import '../models/session_close_eligibility.dart';
import '../models/seating_link.dart';
import '../models/table_merge.dart';
import '../models/session_no_charge_close.dart';
import '../models/order_creation_models.dart';
import 'main_identity_repository.dart';
import '../services/main_backend_client.dart';
import 'main_order_actor_repository.dart';
import 'main_order_cancellation_repository.dart';
import 'main_order_line_cancellation_repository.dart';
import 'main_order_discount_repository.dart';
import 'main_session_discount_repository.dart';

/// Only this adapter knows main paths/DTOs. No demo repositories or direct DB.
class MainOperationsRepository {
  MainOperationsRepository(this.identity);
  final MainIdentityRepository identity;
  late final actors = MainOrderActorRepository(identity);
  late final tableTransfers = MainTableTransferRepository(identity);
  final _cancellations =
      <
        (String?, String?, String, String, String),
        MainOrderCancellationRepository
      >{};
  final _discounts =
      <(String?, String?, String, String), MainSessionDiscountRepository>{};
  final _orderDiscounts =
      <(String?, String?, String, String), MainOrderDiscountRepository>{};

  MainOrderCancellationRepository orderCancellation(
    String orderId,
    String sessionId,
    String branchId,
  ) {
    final key = (
      identity.user?.tenantId,
      identity.user?.id,
      branchId,
      sessionId,
      orderId,
    );
    final previous = _cancellations[key];
    if (previous != null && (previous.sending || previous.canRetry)) {
      return previous;
    }
    return _cancellations[key] = MainOrderCancellationRepository(
      this,
      orderId,
      sessionId,
      branchId,
    );
  }

  final _lineCancellations =
      <
        (String?, String?, String, String, String),
        MainOrderLineCancellationRepository
      >{};

  MainOrderLineCancellationRepository orderLineCancellation(
    String orderId,
    String sessionId,
    String branchId,
  ) {
    final key = (
      identity.user?.tenantId,
      identity.user?.id,
      branchId,
      sessionId,
      orderId,
    );
    final previous = _lineCancellations[key];
    if (previous != null && (previous.sending || previous.canRetry)) {
      return previous;
    }
    return _lineCancellations[key] = MainOrderLineCancellationRepository(
      this,
      orderId,
      sessionId,
      branchId,
    );
  }

  MainSessionDiscountRepository sessionDiscount(
    String sessionId,
    String branchId,
  ) {
    final key = (
      identity.user?.tenantId,
      identity.user?.id,
      branchId,
      sessionId,
    );
    final previous = _discounts[key];
    if (previous != null && (previous.sending || previous.uncertain)) {
      return previous;
    }
    return _discounts[key] = MainSessionDiscountRepository(
      this,
      sessionId,
      branchId,
    );
  }

  /// The discount of one takeaway or counter order. A request that got no answer stays here, so opening the order again checks that
  /// same request instead of sending a new one.
  MainOrderDiscountRepository orderDiscount(String orderId, String branchId) {
    final key = (identity.user?.tenantId, identity.user?.id, branchId, orderId);
    final previous = _orderDiscounts[key];
    if (previous != null && (previous.sending || previous.uncertain)) {
      return previous;
    }
    return _orderDiscounts[key] = MainOrderDiscountRepository(
      this,
      orderId,
      branchId,
    );
  }

  Future<MainOrder> submitCart({
    required String branchId,
    required String requestId,
    required List<CartItem> items,
    required int guestCount,
    required String customerName,
    MainDiningTable? table,
    String? expectedSessionId,
  }) {
    if (guestCount < 1) {
      throw const AuthenticationException('Số khách phải lớn hơn 0.');
    }
    return createOrder(
      branchId: branchId,
      requestId: requestId,
      table: table,
      expectedSessionId: expectedSessionId,
      note: table == null && customerName.isNotEmpty
          ? 'Tên nhận hàng: $customerName'
          : 'Số khách thông báo: $guestCount',
      items: [
        for (final item in items)
          {
            'productId': item.product.id,
            'quantity': item.quantity,
            'note': item.note.trim(),
            'optionIds': item.selectedOptionIds,
          },
      ],
    );
  }

  Future<Object?> _get(String path, {Map<String, String> query = const {}}) =>
      identity.request(
        'GET',
        Uri(
          path: path,
          queryParameters: query.isEmpty ? null : query,
        ).toString(),
      );

  Future<void> requireCounterContract() async {
    try {
      final capabilities = jsonObject(
        await _get('/api/v1/orders/staff/capabilities'),
      );
      if (capabilities['counterIdempotency'] != true ||
          capabilities['counterTableSessions'] != true ||
          capabilities['tableOrderFilter'] != true) {
        throw const AuthenticationException(
          'hệ thống đơn hàng cần cập nhật contract Mobile mới.',
        );
      }
    } on MainBackendException catch (error) {
      if (error.statusCode != 404) rethrow;
      throw const AuthenticationException(
        'hệ thống đơn hàng đang chạy bản cũ. Cần triển khai bản mới trước khi tạo đơn.',
      );
    }
  }

  Future<List<JsonObject>> branches() async =>
      jsonObjects(await _get('/api/v1/identity/branches/active'));
  Future<MainTakeawaySummary?> takeawaySummary(String branchId) async {
    try {
      final result = MainTakeawaySummary.fromJson(
        jsonObject(
          await _get(
            '/api/v1/orders/staff/takeaway-summary',
            query: {'branchId': branchId},
          ),
        ),
      );
      if (result.branchId != branchId) {
        throw const FormatException('Chi nhánh không khớp.');
      }
      return result;
    } on MainBackendException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<JsonObject> branch(String id) async =>
      jsonObject(await _get('/api/v1/identity/branches/$id'));

  /// The areas of a branch with their tables and, as on the website, their facilities (toilets, bar, stairs, zones). The staff floor plan
  /// carries no facility, so they are read from `GET /api/v1/tables/facilities` and kept for a minute (the plan is read again every few
  /// seconds; facilities change only when the manager edits the map). The floor plan does not wait on them: when they cannot be read the
  /// tables are drawn without them.
  Future<List<MainTableArea>> floorPlan(String branchId) async {
    final results = await Future.wait([
      _get('/api/v1/tables/floor-plan', query: {'branchId': branchId}),
      _facilitiesOf(branchId),
    ]);
    final json = jsonObject(results[0]);
    if (json['branchId'] != branchId) {
      throw const FormatException('Chi nhánh không khớp.');
    }
    final facilities = results[1] as List<JsonObject>?;
    return [
      for (final area in jsonObjects(json['areas']))
        MainTableArea.fromJson(
          area['facilities'] != null || facilities == null
              ? area
              : {
                  ...area,
                  'facilities': [
                    for (final f in facilities)
                      if (f['areaId'] == area['id']) f,
                  ],
                },
        ),
    ];
  }

  (String, DateTime, List<JsonObject>)? _facilities;

  Future<List<JsonObject>?> _facilitiesOf(String branchId) async {
    final cached = _facilities;
    if (cached != null &&
        cached.$1 == branchId &&
        DateTime.now().difference(cached.$2) < const Duration(minutes: 1)) {
      return cached.$3;
    }
    try {
      final rows = jsonObjects(
        await _get('/api/v1/tables/facilities', query: {'branchId': branchId}),
      );
      _facilities = (branchId, DateTime.now(), rows);
      return rows;
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      // Whatever goes wrong here, the tables are still drawn: only the facilities are missing.
      return cached?.$1 == branchId ? cached!.$3 : null;
    }
  }

  Future<MainDiningTable> table(String id, String branchId) async {
    final result = MainDiningTable.fromJson(
      jsonObject(await _get('/api/v1/tables/dining-tables/$id')),
    );
    if (result.id != id || result.branchId != branchId) {
      throw const FormatException('Bàn hoặc chi nhánh không khớp.');
    }
    return result;
  }

  Future<List<MainTableSession>> sessions(String branchId) async => jsonObjects(
    await _get('/api/v1/orders/qr/sessions', query: {'branchId': branchId}),
  ).map(MainTableSession.fromJson).toList();
  Future<JsonObject> bill(String sessionId) async =>
      jsonObject(await _get('/api/v1/orders/qr/sessions/$sessionId/bill'));

  Future<SessionCloseEligibility?> closeEligibility(
    String sessionId,
    String branchId,
  ) async {
    try {
      final result = SessionCloseEligibility.fromJson(
        jsonObject(
          await _get('/api/v1/orders/qr/sessions/$sessionId/close-eligibility'),
        ),
      );
      if (result.sessionId != sessionId || result.branchId != branchId) {
        throw const FormatException('Phiên hoặc chi nhánh không khớp.');
      }
      return result;
    } on MainBackendException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Null when Backend has not enabled closing a fully cancelled session without charge.
  Future<SessionNoChargeClose?> noChargeClose(
    String sessionId,
    String branchId,
  ) async {
    try {
      final result = SessionNoChargeClose.fromJson(
        jsonObject(
          await _get('/api/v1/orders/qr/sessions/$sessionId/no-charge-close'),
        ),
      );
      if (result.sessionId != sessionId || result.branchId != branchId) {
        throw const FormatException('Phiên hoặc chi nhánh không khớp.');
      }
      return result;
    } on MainBackendException catch (error) {
      if ({404, 503}.contains(error.statusCode) && error.errorCode == null) {
        return null;
      }
      rethrow;
    }
  }

  /// Closes a session that never produced money. No payment is created; Backend rechecks everything.
  Future<void> closeNoCharge(
    String sessionId,
    String branchId,
    String reason,
  ) async {
    _requireCounter();
    if (identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Vui lòng đổi mật khẩu trước khi thao tác.',
      );
    }
    final text = reason.trim();
    if (text.length < 5 || text.length > 250) {
      throw const AuthenticationException('Nhập lý do từ 5–250 ký tự.');
    }
    final verdict = await noChargeClose(sessionId, branchId);
    if (verdict == null || !verdict.eligible) {
      throw AuthenticationException(
        verdict?.blockedMessage ??
            'Hệ thống chưa bật đóng phiên không thu tiền.',
      );
    }
    await identity.request(
      'POST',
      '/api/v1/orders/qr/sessions/$sessionId/no-charge-close',
      body: {'reason': text},
    );
  }

  /// Null when Backend has not enabled seating links (404/503 without an error code).
  Future<SeatingLink?> seatingLink(String sessionId) async {
    try {
      final result = SeatingLink.fromJson(
        jsonObject(
          await _get('/api/v1/orders/qr/sessions/$sessionId/seating-link'),
        ),
      );
      if (result.sessionId != sessionId) {
        throw const FormatException('Phiên không khớp.');
      }
      return result;
    } on MainBackendException catch (error) {
      if ({404, 503}.contains(error.statusCode) && error.errorCode == null) {
        return null;
      }
      rethrow;
    }
  }

  /// Seats two tables together. Orders, bills and payments stay with their own session.
  Future<SeatingLink> linkSeating(String sessionId, String targetSessionId) =>
      _changeSeating('POST', sessionId, {'targetSessionId': targetSessionId});

  /// Takes one table out of its group. Nothing about orders or money changes.
  Future<SeatingLink> unlinkSeating(String sessionId) =>
      _changeSeating('DELETE', sessionId, null);

  Future<SeatingLink> _changeSeating(
    String method,
    String sessionId,
    Map<String, dynamic>? body,
  ) async {
    _requireCounter();
    if (identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Vui lòng đổi mật khẩu trước khi thao tác.',
      );
    }
    final result = SeatingLink.fromJson(
      jsonObject(
        await identity.request(
          method,
          '/api/v1/orders/qr/sessions/$sessionId/seating-link',
          body: body,
        ),
      ),
    );
    if (result.sessionId != sessionId) {
      throw const FormatException('Phiên không khớp.');
    }
    return result;
  }

  /// Moves the chosen whole orders of [source] to another table: an open table's session ([targetSession]) or a free table
  /// ([freeTable], where a session is opened). The same [key] answers the same request again, so a lost answer is retried safely.
  Future<MoveOrdersResult> moveOrders({
    required MainTableSession source,
    required List<String> orderIds,
    required String key,
    MainTableSession? targetSession,
    MainDiningTable? freeTable,
  }) async {
    _requireCounter();
    if (identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Vui lòng đổi mật khẩu trước khi thao tác.',
      );
    }
    if ((targetSession == null) == (freeTable == null) || orderIds.isEmpty) {
      throw const AuthenticationException('Chọn đơn và đúng một bàn nhận.');
    }
    final actor = identity.user?.id;
    final result = MoveOrdersResult.fromJson(
      jsonObject(
        await identity.request(
          'POST',
          '/api/v1/orders/qr/sessions/${source.id}/move-orders',
          headers: {'Idempotency-Key': key},
          body: {
            'orderIds': orderIds,
            'expectedSourceTableId': source.tableId,
            if (targetSession != null) ...{
              'targetSessionId': targetSession.id,
              'expectedTargetTableId': targetSession.tableId,
            },
            if (freeTable != null) 'targetQrToken': freeTable.qrToken,
          },
        ),
      ),
    );
    if (identity.user?.id != actor) {
      throw const AuthenticationException(
        'Tài khoản đã thay đổi. Chưa xác minh kết quả chuyển đơn.',
      );
    }
    final targetId = targetSession?.tableId ?? freeTable!.id;
    if (result.sourceSessionId != source.id ||
        result.tableId != targetId ||
        result.orders != orderIds.length) {
      throw const FormatException('Kết quả chuyển đơn chưa khớp yêu cầu.');
    }
    return result;
  }

  /// Moves chosen served items ([quantities]: order item id to units) of [source] to another table, which gets them as its own bill.
  /// The same [key] answers the same request again, so a lost answer is retried safely.
  Future<MoveItemsResult> moveItems({
    required MainTableSession source,
    required Map<String, int> quantities,
    required String key,
    MainTableSession? targetSession,
    MainDiningTable? freeTable,
  }) async {
    _requireCounter();
    if (identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Vui lòng đổi mật khẩu trước khi thao tác.',
      );
    }
    if ((targetSession == null) == (freeTable == null) ||
        quantities.isEmpty ||
        quantities.values.any((q) => q < 1)) {
      throw const AuthenticationException('Chọn món và đúng một bàn nhận.');
    }
    final actor = identity.user?.id;
    final ids = quantities.keys.toList()..sort();
    final result = MoveItemsResult.fromJson(
      jsonObject(
        await identity.request(
          'POST',
          '/api/v1/orders/qr/sessions/${source.id}/move-items',
          headers: {'Idempotency-Key': key},
          body: {
            'lines': [
              for (final id in ids) {'itemId': id, 'quantity': quantities[id]},
            ],
            'expectedSourceTableId': source.tableId,
            if (targetSession != null) ...{
              'targetSessionId': targetSession.id,
              'expectedTargetTableId': targetSession.tableId,
            },
            if (freeTable != null) 'targetQrToken': freeTable.qrToken,
          },
        ),
      ),
    );
    if (identity.user?.id != actor) {
      throw const AuthenticationException(
        'Tài khoản đã thay đổi. Chưa xác minh kết quả tách món.',
      );
    }
    final targetId = targetSession?.tableId ?? freeTable!.id;
    if (result.sourceSessionId != source.id ||
        result.tableId != targetId ||
        result.units != quantities.values.fold(0, (a, b) => a + b)) {
      throw const FormatException('Kết quả tách món chưa khớp yêu cầu.');
    }
    return result;
  }

  /// Asks the Backend whether [source] can be merged into [target] (one bill) without changing anything.
  /// Null when the Backend has not enabled table merging (404/503 without an error code).
  Future<MergeCheck?> mergeCheck(
    String targetSessionId,
    String sourceSessionId,
  ) async {
    _requireCounter();
    try {
      final result = MergeCheck.fromJson(
        jsonObject(
          await _get(
            '/api/v1/orders/qr/sessions/$targetSessionId/merge',
            query: {'sourceSessionId': sourceSessionId},
          ),
        ),
      );
      if (result.sessionId != targetSessionId ||
          result.sourceSessionId != sourceSessionId) {
        throw const FormatException('Phiên không khớp.');
      }
      return result;
    } on MainBackendException catch (error) {
      if ({404, 503}.contains(error.statusCode) && error.errorCode == null) {
        return null;
      }
      rethrow;
    }
  }

  /// Moves every unpaid order of [source] to [target], closes the source session: one bill for both tables.
  /// The same [key] answers the same merge again, so a lost answer is retried with the key it was sent with.
  Future<MergeResult> mergeTables({
    required MainTableSession target,
    required MainTableSession source,
    required String key,
  }) async {
    _requireCounter();
    if (identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Vui lòng đổi mật khẩu trước khi thao tác.',
      );
    }
    final actor = identity.user?.id;
    final result = MergeResult.fromJson(
      jsonObject(
        await identity.request(
          'POST',
          '/api/v1/orders/qr/sessions/${target.id}/merge',
          headers: {'Idempotency-Key': key},
          body: {
            'sourceSessionId': source.id,
            'expectedSourceTableId': source.tableId,
            'expectedTargetTableId': target.tableId,
          },
        ),
      ),
    );
    if (identity.user?.id != actor) {
      throw const AuthenticationException(
        'Tài khoản đã thay đổi. Chưa xác minh kết quả gộp bàn.',
      );
    }
    if (result.sessionId != target.id ||
        result.sourceSessionId != source.id ||
        result.tableId != target.tableId) {
      throw const FormatException('Kết quả gộp bàn chưa khớp yêu cầu.');
    }
    return result;
  }

  Future<List<MainOrder>> orders(
    String branchId, {
    int offset = 0,
    String? tableId,
    String? type,
  }) async {
    if (tableId != null || type != null) await requireCounterContract();
    return jsonObjects(
      await _get(
        '/api/v1/orders/',
        query: {
          'branchId': branchId,
          'limit': '30',
          'offset': '$offset',
          'includePaid': 'true',
          'tableId': ?tableId,
          'type': ?type,
        },
      ),
    ).map(MainOrder.fromJson).toList();
  }

  /// How many pages of orders [ordersInRange] reads at most (200 orders each).
  static const rangePages = 5;

  /// The orders taken between the Vietnamese dates [first] and [last] (both included), page after page, newest first. [partial] when
  /// the range had more than [rangePages] pages: what is returned are then the newest ones. The list carries the lines of each order.
  Future<({List<MainOrder> orders, bool partial})> ordersInRange(
    String branchId, {
    required DateTime first,
    required DateTime last,
  }) async {
    String day(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    const pageSize = 200;
    final all = <MainOrder>[];
    for (var page = 0; page < rangePages; page++) {
      final rows = jsonObjects(
        await _get(
          '/api/v1/orders/',
          query: {
            'branchId': branchId,
            'from': day(first),
            'to': day(last),
            'limit': '$pageSize',
            'offset': '${page * pageSize}',
          },
        ),
      ).map(MainOrder.fromJson).toList();
      all.addAll(rows);
      if (rows.length < pageSize) return (orders: all, partial: false);
    }
    return (orders: all, partial: true);
  }

  Future<MainOrder> order(String id, {bool resolveActor = true}) async {
    final json = jsonObject(await _get('/api/v1/orders/$id'));
    if (json['id'] != id) {
      throw const FormatException('Đơn hàng trả về không khớp yêu cầu.');
    }
    if (resolveActor && json['cashierId'] is String) {
      final cashier = json['cashierId'] as String;
      json['cashierName'] = (await actors.names([cashier]))[cashier];
    }
    return MainOrder.fromJson(json);
  }

  Future<List<MainKitchenTicket>> kitchen(String branchId) async {
    final rows = jsonObjects(
      await _get('/api/v1/kitchen/queue', query: {'branchId': branchId}),
    );
    final creators = await actors.forOrders(
      rows.map((r) => r['orderId'] as String),
      branchId,
    );
    return rows.map((row) {
      final actor = creators[row['orderId']];
      return MainKitchenTicket.fromJson({
        ...row,
        'cashierName': actor?['cashierName'],
        'orderedAtUtc': actor?['createdAtUtc'],
        if (actor != null) 'tableNumber': actor['tableNumber'],
      });
    }).toList();
  }

  Future<MainKitchenStickers> stickerPreview(String ticketId) async {
    if (identity.user?.canPrepare != true) {
      throw const AuthenticationException(
        'Chỉ pha chế hoặc quản lý được xem tem.',
      );
    }
    try {
      final result = MainKitchenStickers.fromJson(
        jsonObject(
          await _get('/api/v1/kitchen/tickets/$ticketId/sticker-preview'),
        ),
      );
      if (result.ticketId != ticketId) {
        throw const FormatException('Phiếu tem không khớp.');
      }
      return result;
    } on MainBackendException catch (error) {
      if (error.statusCode == 404) {
        throw const AuthenticationException(
          'Chưa tìm thấy phiếu hoặc hệ thống chưa hỗ trợ xem tem chỉ đọc.',
        );
      }
      if (error.statusCode == 409) {
        throw const AuthenticationException(
          'Phiếu cần kiểm tra phục hồi hoặc dữ liệu tem chưa đầy đủ. Vui lòng liên hệ quản lý.',
        );
      }
      rethrow;
    }
  }

  Future<List<JsonObject>> payments(String orderId, String branchId) async =>
      jsonObjects(
        await _get(
          '/api/v1/payments/transactions/',
          query: {'orderId': orderId, 'branchId': branchId, 'limit': '50'},
        ),
      );

  /// The newest staff notifications; [pageSize] up to 100 (the Backend's limit).
  Future<JsonObject> notifications({int page = 1, int pageSize = 30}) async =>
      jsonObject(
        await _get(
          '/api/v1/customers/staff/notifications',
          query: {'page': '$page', 'pageSize': '$pageSize'},
        ),
      );

  /// Marks one staff notification read for the signed-in person (the Backend remembers it per person, so the dot stays gone).
  Future<void> markNotificationRead(String id) async {
    await identity.request(
      'POST',
      '/api/v1/customers/staff/notifications/${Uri.encodeComponent(id)}/read',
    );
  }

  /// Marks every notification the signed-in person can see as read.
  Future<void> markAllNotificationsRead() async {
    await identity.request(
      'POST',
      '/api/v1/customers/staff/notifications/read-all',
    );
  }

  Future<MainSettlement?> settlement(String orderId, String branchId) async {
    try {
      final result = MainSettlement.fromJson(
        jsonObject(await _get('/api/v1/payments/orders/$orderId/settlement')),
      );
      if (result.orderId != orderId || result.branchId != branchId) {
        throw const FormatException('Đơn hoặc chi nhánh không khớp.');
      }
      return result;
    } on MainBackendException catch (error) {
      if (error.statusCode == 404) {
        return null; // Older Backend: no settlement contract yet.
      }
      rethrow;
    }
  }

  /// The members of the brand whose phone is exactly `phone` (any way of writing it). The Backend searches by part of the number, so the
  /// answer is narrowed here to the same number; more than one entry means the number is shared and the caller must not pick one.
  Future<List<MainCustomerMatch>> findCustomersByPhone(String phone) async {
    _requireCounter();
    final digits = normalizePhone(phone);
    if (digits.length < 9) return const [];
    final json = jsonObject(
      await _get(
        '/api/v1/customers/',
        query: {
          // The last nine digits match "0901234567" and "+84901234567" alike.
          'search': digits.substring(digits.length - 9),
          'pageSize': '20',
        },
      ),
    );
    return [
      for (final row in jsonObjects(json['items']))
        if (row['phone'] is String &&
            normalizePhone(row['phone'] as String) == digits)
          MainCustomerMatch.fromJson(row),
    ];
  }

  /// The members of the brand with exactly this email (the Backend search also matches names and parts of emails, so the answer is
  /// narrowed to the whole address, case ignored).
  Future<List<MainCustomerMatch>> findCustomersByEmail(String email) async {
    _requireCounter();
    final wanted = email.trim().toLowerCase();
    if (!wanted.contains('@')) return const [];
    final json = jsonObject(
      await _get(
        '/api/v1/customers/',
        query: {'search': wanted, 'pageSize': '20'},
      ),
    );
    return [
      for (final row in jsonObjects(json['items']))
        if (row['email'] is String &&
            (row['email'] as String).trim().toLowerCase() == wanted)
          MainCustomerMatch.fromJson(row),
    ];
  }

  /// What a voucher code takes off an order of `amount` for this branch (and this member, when the order is linked to one). Nothing is
  /// used up: the voucher is redeemed when the order is created.
  Future<MainVoucherQuote> quoteVoucher({
    required String code,
    required int amount,
    required String branchId,
    String? customerId,
  }) async {
    _requireCounter();
    return MainVoucherQuote.fromJson(
      jsonObject(
        await identity.request(
          'POST',
          '/api/v1/customers/vouchers/validate',
          body: {
            'code': code.trim(),
            'orderAmount': amount,
            'branchId': branchId,
            'customerId': ?customerId,
          },
        ),
      ),
    );
  }

  Future<MainOrder> createOrder({
    required String branchId,
    required String requestId,
    required List<JsonObject> items,
    MainDiningTable? table,
    String? note,
    String? expectedSessionId,
    String? customerId,
    String? promotionCode,
  }) async {
    _requireCounter();
    if (items.isEmpty ||
        items.length > 50 ||
        items.any(
          (item) =>
              item['quantity'] is! int ||
              (item['quantity'] as int) < 1 ||
              (item['quantity'] as int) > 99,
        )) {
      throw const AuthenticationException(
        'Mỗi đơn gồm 1–50 dòng; số lượng mỗi dòng từ 1–99.',
      );
    }
    await requireCounterContract();
    if (expectedSessionId != null) {
      final contract = jsonObject(
        await _get('/api/v1/orders/staff/capabilities'),
      );
      if (contract['expectedTableSession'] != true) {
        throw const AuthenticationException(
          'Hệ thống cần cập nhật bảo vệ phiên trước khi gọi thêm món.',
        );
      }
    }
    if (identity.user!.mustChangePassword) {
      throw const AuthenticationException(
        'Vui lòng đổi mật khẩu trước khi tạo đơn.',
      );
    }
    if (table != null && (!table.canOrder || table.branchId != branchId)) {
      throw const AuthenticationException(
        'Bàn không thể nhận đơn tại chi nhánh này.',
      );
    }
    return MainOrder.fromJson(
      jsonObject(
        await identity.request(
          'POST',
          '/api/v1/orders/',
          headers: {'Idempotency-Key': requestId},
          body: {
            'branchId': branchId,
            'type': table == null ? 'Takeaway' : 'DineIn',
            'tableId': table?.id,
            'tableNumber': table?.code,
            'tableQrToken': table?.qrToken,
            'expectedSessionId': ?expectedSessionId,
            'customerId': ?customerId,
            'promotionCode': ?promotionCode,
            'note': note,
            'items': items,
          },
        ),
      ),
    );
  }

  Future<void> deliver(String orderId) async {
    _requireCounter();
    await identity.request('POST', '/api/v1/orders/$orderId/deliver');
  }

  Future<void> closeTableSession(String sessionId, String branchId) async {
    _requireCounter();
    if (identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Vui lòng đổi mật khẩu trước khi thao tác.',
      );
    }
    await requireCounterContract();
    final open = await sessions(branchId);
    if (!open.any((session) => session.id == sessionId)) {
      throw const AuthenticationException(
        'Phiên bàn đã thay đổi. Vui lòng tải lại.',
      );
    }
    final currentBill = await bill(sessionId);
    if (money(currentBill['due']) != 0) {
      throw const AuthenticationException(
        'Không thể kết thúc phiên khi còn tiền chưa thanh toán.',
      );
    }
    // The server rechecks unsettled orders; a client snapshot is never permission to close.
    await identity.request(
      'POST',
      '/api/v1/orders/qr/sessions/$sessionId/close',
    );
  }

  Future<JsonObject> transferTableSession(
    String sessionId,
    MainDiningTable source,
    MainDiningTable target,
  ) => tableTransfers.move(sessionId, source, target);

  Future<void> updateKitchen(
    String ticketId,
    String status, {
    String? expectedStatus,
    int? expectedRemakeCount,
  }) async {
    if (identity.user?.canPrepare != true) {
      throw const AuthenticationException(
        'Chỉ Barista hoặc quản lý được cập nhật pha chế.',
      );
    }
    if (!{'Brewing', 'ReadyForPickup'}.contains(status)) {
      throw const AuthenticationException('Trạng thái pha chế không phù hợp.');
    }
    final conditional = expectedStatus != null || expectedRemakeCount != null;
    if (conditional) {
      if (expectedStatus == null ||
          expectedRemakeCount == null ||
          expectedRemakeCount < 0) {
        throw const AuthenticationException('Trạng thái phiếu không hợp lệ.');
      }
      late final JsonObject capabilities;
      try {
        capabilities = jsonObject(
          await identity.request('GET', '/api/v1/kitchen/staff/capabilities'),
        );
      } on MainBackendException catch (error) {
        if (error.statusCode != 404) rethrow;
        throw const AuthenticationException(
          'Hệ thống chưa hỗ trợ cập nhật phiếu an toàn. Vui lòng cập nhật hệ thống.',
        );
      }
      if (capabilities['conditionalTicketUpdatesVersion'] != 1) {
        throw const AuthenticationException(
          'Hệ thống chưa hỗ trợ cập nhật phiếu an toàn. Vui lòng cập nhật hệ thống.',
        );
      }
    }
    await identity.request(
      'PUT',
      '/api/v1/kitchen/tickets/$ticketId/status',
      body: {
        'status': status,
        if (conditional) 'expectedStatus': expectedStatus,
        if (conditional) 'expectedRemakeCount': expectedRemakeCount,
      },
    );
  }

  void _requireCounter() {
    if (identity.user?.canOperateCounter != true) {
      throw const AuthenticationException(
        'Vai trò hiện tại không được thao tác tại quầy.',
      );
    }
  }
}
