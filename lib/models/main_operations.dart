import 'table_model.dart';

typedef JsonObject = Map<String, dynamic>;
JsonObject jsonObject(Object? value) => value as JsonObject;
List<JsonObject> jsonObjects(Object? value) =>
    (value as List).map(jsonObject).toList();
int money(Object? value) {
  final number = value as num;
  if (!number.isFinite || number != number.roundToDouble()) {
    throw const FormatException('Số tiền không hợp lệ.');
  }
  return number.toInt();
}

class MainDiningTable {
  MainDiningTable.fromJson(JsonObject json)
    : id = json['id'] as String,
      code = json['tableCode'] as String,
      areaId = json['areaId'] as String,
      areaName = json['areaName'] as String,
      branchId = json['branchId'] as String,
      capacity = json['capacity'] as int,
      status = json['status'] as String,
      qrToken = json['qrToken'] as String,
      positionX = json['positionX'] is int ? json['positionX'] as int : null,
      positionY = json['positionY'] is int ? json['positionY'] as int : null;

  final String id, code, areaId, areaName, branchId, status, qrToken;
  final int capacity;

  /// Where the manager put the table on the floor grid (cells), when the Backend says so; null = not placed yet.
  final int? positionX, positionY;
  bool get placed => positionX != null && positionY != null;
  bool get canOrder => status == 'Available' || status == 'Occupied';
  String get statusLabel => switch (status) {
    'Available' => 'Trống',
    'Occupied' => 'Có khách',
    'OutOfService' => 'Ngừng phục vụ',
    _ => 'Chưa xác định',
  };

  /// Rendering only; business rules always use the original status above.
  /// `guestCount` is only the number read back from the session's own orders; it is never guessed from seats.
  TableModel presentation({MainTableSession? session, int? guestCount}) =>
      TableModel(
        id: id,
        code: code,
        area: TableArea.groundFloor,
        areaName: areaName,
        status: !canOrder
            ? TableStatus.cleaning
            : session != null || status == 'Occupied'
            ? TableStatus.occupied
            : TableStatus.vacant,
        seatCount: capacity,
        description: areaName,
        activeSessionId: session?.id,
        startedAt: session?.openedAt,
        hasActiveGuestSession: session != null,
        guestCount: guestCount ?? 0,
      );
}

/// A thing on the floor that is not a table (bar, cashier, toilets, stairs, entrance, zones), placed on the same grid as the tables.
class MainAreaFacility {
  const MainAreaFacility({
    required this.type,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.note,
  });
  final String type;
  final int x, y, width, height;
  final String? note;

  /// A facility the Backend described completely; anything else is left out rather than guessed.
  static MainAreaFacility? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final type = raw['type'];
    final x = raw['positionX'], y = raw['positionY'];
    final w = raw['width'], h = raw['height'];
    if (type is! String || x is! int || y is! int || w is! int || h is! int) {
      return null;
    }
    if (w < 1 || h < 1) return null;
    final note = (raw['note'] as String?)?.trim();
    return MainAreaFacility(
      type: type,
      x: x,
      y: y,
      width: w,
      height: h,
      note: note == null || note.isEmpty ? null : note,
    );
  }
}

class MainTableArea {
  MainTableArea.fromJson(JsonObject json)
    : id = json['id'] as String,
      name = json['name'] as String,
      tables = jsonObjects(
        json['tables'],
      ).map(MainDiningTable.fromJson).toList(),
      facilities = [
        for (final raw in (json['facilities'] as List<Object?>? ?? const []))
          ?MainAreaFacility.tryParse(raw),
      ];
  final String id, name;
  final List<MainDiningTable> tables;

  /// Facilities with a place on the grid (optional: older Backends send none).
  final List<MainAreaFacility> facilities;
}

class MainTableSession {
  MainTableSession.fromJson(JsonObject json)
    : id = json['id'] as String,
      tableId = json['tableId'] as String,
      tableCode = json['tableCode'] as String,
      openedAt = DateTime.parse(json['openedAtUtc'] as String).toLocal(),
      due = money(json['due']),
      orderCount = json['orders'] is int ? json['orders'] as int : null,
      billRequested = json['billRequestedAtUtc'] != null,
      billRequestedAt = DateTime.tryParse(
        json['billRequestedAtUtc']?.toString() ?? '',
      )?.toLocal(),
      billRequestedMethod = json['billRequestedMethod'] as String?;
  final String id, tableId, tableCode;
  final DateTime openedAt;

  /// When the guest asked for the bill, when the Backend says when.
  final DateTime? billRequestedAt;

  /// How the guest said they would pay when asking for the bill: `Cash` or `Transfer`, when the Backend says.
  final String? billRequestedMethod;

  /// The same in the cashier's words; null when the Backend did not say.
  String? get billRequestedLabel => switch (billRequestedMethod) {
    'Cash' => 'Tiền mặt',
    'Transfer' => 'Chuyển khoản',
    _ => null,
  };
  final int due;

  /// How many orders of the session are still alive (cancelled ones are not counted), when the Backend says.
  final int? orderCount;

  /// The Backend says the session has no live order left (all were cancelled, or none was placed). It stays open: a session that ever
  /// had an order cannot be closed by the staff unless its bill was paid.
  bool get hasNoOrders => orderCount == 0;
  final bool billRequested;
}

int wholeVnd(Object? value) {
  if (value is! num || !value.isFinite || value < 0 || value != value.round()) {
    throw const FormatException('Số tiền hệ thống phải là số đồng hợp lệ.');
  }
  return value.toInt();
}

class MainOrder {
  MainOrder.fromJson(JsonObject json)
    : id = json['id'] as String,
      code = json['orderCode'] as String,
      branchId = json['branchId'] as String?,
      status = json['status'] as String,
      paymentStatus = json['paymentStatus'] as String,
      paidWith =
          '${json['paymentMethod'] ?? ''} ${json['paymentProvider'] ?? ''}'
              .trim(),
      fulfillmentMode = json['fulfillmentMode'] as String? ?? 'WholeOrder',
      type = json['type'] as String,
      amount = wholeVnd(json['finalAmount']),
      originalAmount = json['originalAmount'] == null
          ? null
          : wholeVnd(json['originalAmount']),
      discountAmount = json['discountAmount'] == null
          ? null
          : wholeVnd(json['discountAmount']),
      tableId = json['tableId'] as String?,
      sessionId = json['tableSessionId'] as String?,
      tableCode = json['tableNumber'] as String?,
      cashierId = json['cashierId'] as String?,
      cashierName = json['cashierName'] as String?,
      customerId = json['customerId'] as String?,
      note = json['note'] as String?,
      createdAt = DateTime.parse(json['createdAtUtc'] as String).toLocal(),
      deliveredAt = json['deliveredAtUtc'] == null
          ? null
          : DateTime.parse(json['deliveredAtUtc'] as String).toLocal(),
      readyAt = DateTime.tryParse(
        json['readyAtUtc']?.toString() ?? '',
      )?.toLocal(),
      pickupSlotStart = DateTime.tryParse(
        json['pickupSlotStartUtc']?.toString() ?? '',
      )?.toLocal(),
      items = jsonObjects(json['items'] ?? []);
  final String id, code, status, paymentStatus, type;

  /// The payment method and provider the Backend reports, as one text (the list has only the provider, the order has both); empty when
  /// unpaid or not reported.
  final String paidWith;
  final String fulfillmentMode;
  final String? branchId;
  final String? cashierName;
  final String? tableId, sessionId, tableCode, cashierId, customerId, note;
  final int amount;
  final int? originalAmount, discountAmount;
  final DateTime createdAt;
  final DateTime? deliveredAt;

  /// When the Bar finished the order, when the Backend says so (the order list does not carry it, the order itself does).
  final DateTime? readyAt;

  /// The time a guest chose to collect a pre-order, when the order is one.
  final DateTime? pickupSlotStart;
  final List<JsonObject> items;
  bool get canDeliver =>
      fulfillmentMode == 'WholeOrder' &&
      status == 'Ready' &&
      deliveredAt == null &&
      {'DineIn', 'Takeaway'}.contains(type);
  String get serviceLabel => switch (type) {
    'DineIn' => 'Bàn ${tableCode ?? 'chưa xác định'}',
    'Takeaway' => 'Mang về tại quầy',
    _ => 'Loại phục vụ chưa hỗ trợ',
  };
  bool get isVoid => {'Cancelled', 'NoShow', 'Unfulfillable'}.contains(status);
  bool get canCollectCash =>
      type == 'Takeaway' &&
      {'Pending', 'Confirmed', 'Preparing', 'Ready'}.contains(status) &&
      paymentStatus == 'Unpaid' &&
      amount > 0;
  String get statusLabel => switch (status) {
    'Pending' => 'Chờ xác nhận',
    'Confirmed' => 'Chờ Bar',
    'Preparing' => 'Đang pha chế',
    'Ready' => deliveredAt == null ? 'Sẵn sàng phục vụ' : 'Đã giao món',
    'Completed' => 'Hoàn tất',
    'Cancelled' => 'Đã hủy',
    'NoShow' => 'Khách không nhận',
    'Unfulfillable' => 'Không thể phục vụ',
    _ => 'Chưa xác định',
  };

  /// How the order was paid, in words, when the Backend says: cash, QR (payOS and other e-wallets), bank transfer or card. Null when unpaid
  /// or when the text is not one of those (nothing is guessed).
  String? get methodLabel {
    if (!{'Paid', 'PartiallyPaid'}.contains(paymentStatus)) return null;
    final text = paidWith.toLowerCase();
    if (text.contains('cash') || text.contains('tiền mặt')) return 'Tiền mặt';
    if (text.contains('payos') ||
        text.contains('qr') ||
        text.contains('ewallet')) {
      return 'QR';
    }
    if (text.contains('transfer') || text.contains('bank')) {
      return 'Chuyển khoản';
    }
    if (text.contains('card')) return 'Thẻ';
    return null;
  }

  String get paymentLabel => switch (paymentStatus) {
    'Unpaid' => 'Chưa thanh toán',
    'PartiallyPaid' => 'Thanh toán một phần',
    'Paid' => 'Đã thanh toán',
    'Refunded' => 'Đã hoàn tiền',
    _ => 'Chưa xác định',
  };
}

class MainKitchenTicket {
  MainKitchenTicket.fromJson(JsonObject json)
    : id = json['id'] as String,
      cashierName = json['cashierName'] as String?,
      orderedAt = json['orderedAtUtc'] == null
          ? null
          : DateTime.parse(json['orderedAtUtc'] as String).toLocal(),
      orderType = json['orderType'] as String? ?? 'Unknown',
      orderId = json['orderId'] as String,
      code = json['orderCode'] as String,
      status = json['status'] as String,
      remakeCount = json['remakeCount'] as int? ?? 0,
      tableCode = json['tableNumber'] as String?,
      cups = json['totalCups'] as int,
      createdAt = json['createdAtUtc'] == null
          ? null
          : DateTime.parse(json['createdAtUtc'] as String).toLocal(),
      items = jsonObjects(json['items']);
  final String id, orderId, code, status;
  final String orderType;
  final String? tableCode;
  final int cups;
  final int remakeCount;
  final DateTime? createdAt;
  final String? cashierName;
  final DateTime? orderedAt;
  final List<JsonObject> items;
  String get statusLabel => switch (status) {
    'Pending' => 'Chờ pha chế',
    'Brewing' => 'Đang pha chế',
    'ReadyForPickup' => 'Chờ phục vụ',
    'Completed' => 'Hoàn tất',
    'Cancelled' => 'Đã hủy',
    _ => 'Chưa xác định',
  };
}
