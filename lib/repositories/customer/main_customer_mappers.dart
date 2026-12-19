import '../../models/customer/customer_models.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';

/// Pure mapping of the guest (table QR) Backend responses to the app models. A shape the app does not understand throws
/// [FormatException] / [TypeError]; the repository turns that into one honest "malformed data" message.
abstract final class MainCustomerMappers {
  /// `GET /api/v1/tables/public/branches/{id}/floor-plan` → the map a guest sees. Each area is a floor. Tables and facilities (toilets, bar,
  /// cashier, stairs, entrance, zones) stand on one grid the manager set (cells, not metres), so their places are normalised over the part of
  /// the grid actually used, and the floor takes the shape of that part (kept readable: never thinner than 3:4 or wider than 8:5). A table nobody
  /// placed is not drawn, never guessed; a facility of a kind this app does not know is left out. Every area is a floor, as on the website,
  /// even one with nothing to draw yet. The website's floor editor saves places in layout units (one cell = 40), older plans in cells: an area
  /// whose tables all sit below 40 is read as cells, as the website does. No occupancy and no version exist on the server: the layout says
  /// so. Null when the branch has no area.
  static IndoorLayout? indoorLayout(Object? json, String branchId) {
    final map = jsonObject(json);
    final floors = <MapFloor>[];
    for (final item in (map['areas'] as List<Object?>? ?? const [])) {
      final area = jsonObject(item);
      final given = <(String, int, int)>[];
      for (final raw in (area['tables'] as List<Object?>? ?? const [])) {
        final table = jsonObject(raw);
        final x = table['positionX'];
        final y = table['positionY'];
        if (x is int && y is int) {
          given.add(((table['tableCode'] as String).trim(), x, y));
        }
      }
      final asCells = given.every((t) => t.$2 < _cell && t.$3 < _cell);
      final placed = [
        for (final (code, x, y) in given)
          asCells
              ? (code, x.toDouble(), y.toDouble())
              : (code, x / _cell, y / _cell),
      ];
      final facilities = <(FacilityType, int, int, int, int, String?)>[];
      for (final raw in (area['facilities'] as List<Object?>? ?? const [])) {
        final facility = jsonObject(raw);
        final type = _facilityType(facility['type']);
        final x = facility['positionX'];
        final y = facility['positionY'];
        final w = facility['width'];
        final h = facility['height'];
        if (type == null || x is! int || y is! int || w is! int || h is! int) {
          continue;
        }
        if (w < 1 || h < 1) continue;
        final note = (facility['note'] as String?)?.trim();
        facilities.add((
          type,
          x,
          y,
          w,
          h,
          note == null || note.isEmpty ? null : note,
        ));
      }
      if (placed.isEmpty && facilities.isEmpty) {
        floors.add(
          MapFloor(
            id: area['id'] as String,
            label: (area['name'] as String).trim(),
            aspectRatio: 1.6,
            facilities: const [],
            tables: const [],
          ),
        );
        continue;
      }

      // The part of the grid that is used: every placed table and every cell a facility covers.
      final xs = [
        for (final t in placed) t.$2,
        for (final f in facilities) f.$2.toDouble(),
      ];
      final ys = [
        for (final t in placed) t.$3,
        for (final f in facilities) f.$3.toDouble(),
      ];
      final endXs = [
        for (final t in placed) t.$2,
        for (final f in facilities) (f.$2 + f.$4 - 1).toDouble(),
      ];
      final endYs = [
        for (final t in placed) t.$3,
        for (final f in facilities) (f.$3 + f.$5 - 1).toDouble(),
      ];
      final minX = xs.reduce((a, b) => a < b ? a : b);
      final minY = ys.reduce((a, b) => a < b ? a : b);
      final columns = endXs.reduce((a, b) => a > b ? a : b) - minX + 1;
      final rows = endYs.reduce((a, b) => a > b ? a : b) - minY + 1;
      floors.add(
        MapFloor(
          id: area['id'] as String,
          label: (area['name'] as String).trim(),
          aspectRatio: (columns / rows).clamp(.75, 1.6),
          facilities: [
            for (final (type, x, y, w, h, note) in facilities)
              MapFacility(
                type: type,
                x: (x - minX) / columns,
                y: (y - minY) / rows,
                w: w / columns,
                h: h / rows,
                note: note,
              ),
          ],
          tables: [
            for (final (code, x, y) in placed)
              MapTable(code, (x - minX + .5) / columns, (y - minY + .5) / rows),
          ],
        ),
      );
    }
    if (floors.isEmpty) return null;
    return IndoorLayout(
      branchId: branchId,
      version: 0,
      floors: floors,
      occupancyKnown: false,
      versioned: false,
    );
  }

  /// One cell of the website's floor editor, in layout units.
  static const _cell = 40;

  static FacilityType? _facilityType(Object? value) => switch (value) {
    'Wc' => FacilityType.wc,
    'Bar' => FacilityType.bar,
    'Cashier' => FacilityType.cashier,
    'Stairs' => FacilityType.stairs,
    'Entrance' => FacilityType.entrance,
    'AirConditioned' => FacilityType.aircon,
    'Outdoor' => FacilityType.outdoor,
    'Balcony' => FacilityType.balcony,
    _ => null,
  };

  /// `GET/PUT /api/v1/orders/qr/cart…` → [SharedCart]. Money is whole VND; a fraction is refused, never rounded.
  static SharedCart cart(Object? json) {
    final map = jsonObject(json);
    final sessionId = map['sessionId'] as String;
    final version = map['version'] as String? ?? '';
    final lines = <SharedCartLine>[
      for (final raw in jsonObjects(map['lines']))
        () {
          final options = raw['options'] == null
              ? const <JsonObject>[]
              : jsonObjects(raw['options']);
          return SharedCartLine(
            lineId: raw['lineId'] as String,
            productId: raw['productId'] as String,
            productName: (raw['productName'] as String).trim(),
            quantity: raw['quantity'] as int,
            unitPrice: money(raw['unitPrice']),
            totalPrice: money(raw['totalPrice']),
            note: ((raw['note'] as String?) ?? '').trim(),
            optionIds: [for (final o in options) o['optionId'] as String],
            optionLabels: [for (final o in options) o['name'] as String],
            problem: raw['problem'] as String?,
          );
        }(),
    ];
    return SharedCart(
      sessionId: sessionId,
      lines: lines,
      version: version,
      total: money(map['total']),
      hasProblems: map['hasProblems'] == true,
    );
  }

  /// Backend order status → what the guest sees. Forward-only ranking is done by the order controller.
  static GuestOrderStatus status(String? status, {DateTime? deliveredAt}) {
    final mapped = switch (status) {
      'Cancelled' || 'NoShow' || 'Unfulfillable' => GuestOrderStatus.cancelled,
      'Completed' => GuestOrderStatus.served,
      'Ready' => GuestOrderStatus.ready,
      'Preparing' => GuestOrderStatus.preparing,
      _ => GuestOrderStatus.received,
    };
    if (mapped != GuestOrderStatus.cancelled && deliveredAt != null) {
      return GuestOrderStatus.served;
    }
    return mapped;
  }

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.parse(value).toLocal() : null;

  /// An order of the session: `OrderResponse` (checkout, by-key) or one entry of `QrBillResponse.orders`.
  /// [round] is the position of the order among the orders of the table (1, 2, …); the checkout answer does not carry it.
  static GuestOrder order(
    Object? json, {
    required String sessionId,
    int round = 1,
    String operationKey = '',
  }) {
    final map = jsonObject(json);
    final id = (map['id'] ?? map['orderId']) as String;
    final created = _time(map['createdAtUtc'] ?? map['createdAt'])!;
    final deliveredAt = _time(map['deliveredAtUtc']);
    final readyAt = _time(map['readyAtUtc']);
    final status = MainCustomerMappers.status(
      map['status'] as String?,
      deliveredAt: deliveredAt,
    );
    return GuestOrder(
      id: id,
      code: map['orderCode'] as String,
      sessionId: sessionId,
      round: round,
      operationKey: operationKey,
      createdAt: created,
      status: status,
      note: ((map['note'] as String?) ?? '').trim(),
      discount: map['discountAmount'] == null
          ? 0
          : money(map['discountAmount']),
      promotionCode: (map['promotionCode'] as String?)?.trim(),
      statusTimes: {
        GuestOrderStatus.received: created,
        GuestOrderStatus.ready: ?readyAt,
        GuestOrderStatus.served: ?deliveredAt,
      },
      lines: [
        for (final item in jsonObjects(map['items']))
          GuestOrderLine(
            productId: item['productId'] as String,
            name: (item['productName'] as String).trim(),
            optionLabels: item['options'] == null
                ? const []
                : [
                    for (final o in jsonObjects(item['options']))
                      o['name'] as String,
                  ],
            note: ((item['note'] as String?) ?? '').trim(),
            quantity: item['quantity'] as int,
            unitPrice: money(item['unitPrice']),
          ),
      ],
    );
  }

  /// `GET /api/v1/orders/qr/session/bill` → the bill the guest watches. The guest never pays in the app: [SessionBill.attempt] stays null.
  static SessionBill bill(Object? json) {
    final map = jsonObject(json);
    final sessionId = map['sessionId'] as String;
    final raw = jsonObjects(map['orders'])
      ..sort(
        (a, b) => DateTime.parse(
          a['createdAtUtc'] as String,
        ).compareTo(DateTime.parse(b['createdAtUtc'] as String)),
      );
    final orders = [
      for (var i = 0; i < raw.length; i++)
        order(raw[i], sessionId: sessionId, round: i + 1),
    ];
    final total = money(map['total']);
    final due = money(map['due']);
    return SessionBill(
      sessionId: sessionId,
      orders: orders,
      paid: total > 0 && due <= 0,
    );
  }

  /// The session state the guest needs from the same bill answer.
  static TableSession session(TableSession known, Object? json) {
    final map = jsonObject(json);
    final closed = map['status'] == 'Closed';
    final total = money(map['total']);
    final due = money(map['due']);
    return known.copyWith(
      status: closed
          ? TableSessionStatus.closed
          : (total > 0 && due <= 0)
          ? TableSessionStatus.paid
          : TableSessionStatus.open,
      checkoutLocked: map['checkoutLocked'] == true,
    );
  }

  // ---- Member account (R5) --------------------------------------------------------------------------------------

  /// Name of the loyalty tier the guest sees. An unknown value is shown as the plain member tier, never as an empty label.
  static String tierLabel(Object? tier) => switch (tier) {
    'Silver' || 1 => 'Thành viên Bạc',
    'Gold' || 2 => 'Thành viên Vàng',
    _ => 'Thành viên',
  };

  static DateTime? _date(Object? value) {
    if (value is! String || value.isEmpty) return null;
    final parsed = DateTime.tryParse(value);
    return parsed == null
        ? null
        : DateTime(parsed.year, parsed.month, parsed.day);
  }

  /// Accounts created with a phone number carry a placeholder address nobody reads: it is not shown as their email.
  static String _realEmail(String email) =>
      email.toLowerCase().endsWith('@phone.aicos.invalid') ? '' : email;

  /// `AuthResponse.user` (who is signed in) plus, when the customer service answered, `GET /customers/me` (tier, points, birthday).
  /// Without the profile the tier and points stay unknown ([CustomerIdentity.detailsKnown] false), never zero.
  static CustomerIdentity identity(JsonObject user, [JsonObject? profile]) {
    String text(Object? v) => ((v as String?) ?? '').trim();
    final name = text(profile?['fullName']).isNotEmpty
        ? text(profile?['fullName'])
        : text(user['fullName']);
    return CustomerIdentity(
      id: user['id'] as String,
      displayName: name,
      email: _realEmail(
        text(profile?['email']).isNotEmpty
            ? text(profile?['email'])
            : text(user['email']),
      ),
      // An account made with a phone number has its number on the identity side even before the brand profile has one.
      phone: text(profile?['phone']).isNotEmpty
          ? text(profile?['phone'])
          : text(user['phone']),
      tier: profile == null ? '' : tierLabel(profile['tier']),
      points: profile == null ? 0 : (profile['pointsBalance'] as num).toInt(),
      birthday: profile == null ? null : _date(profile['birthday']),
      detailsKnown: profile != null,
    );
  }

  /// `GET /customers/me/vouchers` row → voucher. The Backend sends no title: it is built from the discount. A voucher that is used, revoked or
  /// expired is not shown (null).
  static CustomerVoucher? voucher(JsonObject map, DateTime now) {
    final expires = DateTime.parse(map['expiresAtUtc'] as String).toLocal();
    if (map['status'] != 'Active' ||
        map['isExpired'] == true ||
        !expires.isAfter(now)) {
      return null;
    }
    final value = money(map['value']);
    final percent = map['discountType'] == 'Percentage';
    final minimum = map['minOrderAmount'] == null
        ? null
        : money(map['minOrderAmount']);
    return CustomerVoucher(
      id: map['id'] as String,
      title: percent ? 'Giảm $value%' : 'Giảm ${formatVnd(value)}',
      description: minimum == null || minimum <= 0
          ? 'Dùng cho mọi đơn hàng'
          : 'Cho đơn từ ${formatVnd(minimum)}',
      code: (map['code'] as String).trim(),
      expiresAt: expires,
    );
  }

  /// `GET /orders/mine` row → history entry. A cancelled order is not a purchase (null). [branchName] resolves the branch id; unknown stays honest.
  static CustomerPastOrder? pastOrder(
    JsonObject map,
    String Function(String branchId) branchName,
  ) {
    final status = map['status'] as String?;
    if (status == 'Cancelled' || status == 'NoShow') return null;
    final items = map['items'] == null
        ? const <JsonObject>[]
        : jsonObjects(map['items']);
    final summary = items.isEmpty
        ? '${map['itemCount']} món'
        : items
              .map(
                (i) =>
                    '${i['quantity']}× ${(i['productName'] as String).trim()}',
              )
              .take(3)
              .join(', ');
    return CustomerPastOrder(
      code: map['orderCode'] as String,
      branchName: branchName(map['branchId'] as String),
      date: DateTime.parse(map['createdAtUtc'] as String).toLocal(),
      total: money(map['finalAmount']),
      summary: items.length > 3 ? '$summary…' : summary,
    );
  }

  /// `GET /orders/mine` row → an order still being made, or null (finished, cancelled, served, or a pre-order not paid yet, which the
  /// pre-order screens already show). Counter and take-away orders the shop attached to the member come through here too.
  static CustomerLiveOrder? liveOrder(
    JsonObject map,
    String Function(String branchId) branchName,
  ) {
    final status = switch (map['status']) {
      'Pending' || 'Confirmed' => GuestOrderStatus.received,
      'Preparing' => GuestOrderStatus.preparing,
      'Ready' => GuestOrderStatus.ready,
      _ => null,
    };
    if (status == null) return null;
    // A ready order that was already handed over, or one the Backend closed, is finished.
    if (map['deliveredAtUtc'] != null || map['completedAtUtc'] != null) {
      return null;
    }
    final preOrder = map['pickupSlotStartUtc'] != null;
    if (preOrder && map['paymentStatus'] != 'Paid') return null;
    final table = ((map['tableNumber'] as String?) ?? '').trim();
    final kind = preOrder
        ? CustomerLiveKind.preOrder
        : map['type'] == 'Takeaway'
        ? CustomerLiveKind.takeaway
        : table.isEmpty
        ? CustomerLiveKind.counter
        : CustomerLiveKind.table;
    return CustomerLiveOrder(
      id: map['id'] as String,
      code: map['orderCode'] as String,
      kind: kind,
      status: status,
      branchName: branchName(map['branchId'] as String),
      createdAt: DateTime.parse(map['createdAtUtc'] as String).toLocal(),
    );
  }

  // ---- Notifications (R6) ---------------------------------------------------------------------------------------

  /// One row of `GET /customers/me/notifications` (the member's inbox). It belongs to the account, not to a table: [CustomerNotification.sessionId]
  /// stays null and [CustomerNotification.customerId] is the member. The text is the server's.
  static CustomerNotification notification(JsonObject map, String memberId) =>
      CustomerNotification(
        id: map['id'] as String,
        kind: CustomerNotificationKind.order,
        title: (map['title'] as String).trim(),
        message: ((map['body'] as String?) ?? '').trim(),
        createdAt: DateTime.parse(map['createdAtUtc'] as String).toLocal(),
        customerId: memberId,
        orderId: map['orderId'] as String?,
        orderCode: map['orderCode'] as String?,
        isRead: map['isRead'] == true || map['readAtUtc'] != null,
      );

  /// What a guest is told when an order of the table changes. Made on this phone (the Backend has no inbox for a guest), one per order and
  /// status, so a repeat never doubles it.
  static CustomerNotification statusNotification(
    GuestOrder order,
    TableSession session,
    DateTime now,
  ) {
    final table = session.tableCode;
    final (title, message) = switch (order.status) {
      GuestOrderStatus.received => (
        'Đã nhận đơn',
        'Đơn ${order.code} của bàn $table đã được ghi nhận.',
      ),
      GuestOrderStatus.preparing => (
        'Đang pha chế',
        'Đơn ${order.code} đang được pha chế.',
      ),
      GuestOrderStatus.ready => (
        'Đã pha xong',
        'Đơn ${order.code} đã sẵn sàng, nhân viên sẽ mang ra bàn $table.',
      ),
      GuestOrderStatus.served => (
        'Đã phục vụ',
        'Đơn ${order.code} đã được phục vụ tại bàn $table.',
      ),
      GuestOrderStatus.cancelled => (
        'Đơn đã hủy',
        'Đơn ${order.code} đã bị hủy.',
      ),
    };
    return CustomerNotification(
      id: '${order.id}:${order.status.name}',
      kind: CustomerNotificationKind.order,
      title: title,
      message: message,
      createdAt: now,
      sessionId: session.id,
      orderId: order.id,
    );
  }

  /// "The table paid" for a guest, once per session.
  static CustomerNotification paidNotification(
    TableSession session,
    DateTime now,
  ) => CustomerNotification(
    id: '${session.id}:paid',
    kind: CustomerNotificationKind.order,
    title: 'Bàn đã thanh toán',
    message: 'Bàn ${session.tableCode} đã thanh toán. Cảm ơn bạn!',
    createdAt: now,
    sessionId: session.id,
  );
}
