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
      qrToken = json['qrToken'] as String;

  final String id, code, areaId, areaName, branchId, status, qrToken;
  final int capacity;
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

class MainTableArea {
  MainTableArea.fromJson(JsonObject json)
    : id = json['id'] as String,
      name = json['name'] as String,
      tables = jsonObjects(
        json['tables'],
      ).map(MainDiningTable.fromJson).toList();
  final String id, name;
  final List<MainDiningTable> tables;
}

class MainTableSession {
  MainTableSession.fromJson(JsonObject json)
    : id = json['id'] as String,
      tableId = json['tableId'] as String,
      tableCode = json['tableCode'] as String,
      openedAt = DateTime.parse(json['openedAtUtc'] as String).toLocal(),
      due = money(json['due']),
      billRequested = json['billRequestedAtUtc'] != null;
  final String id, tableId, tableCode;
  final DateTime openedAt;
  final int due;
  final bool billRequested;
}

int wholeVnd(Object? value) {
  if (value is! num || !value.isFinite || value < 0 || value != value.round()) {
    throw const FormatException('Số tiền Backend phải là số đồng hợp lệ.');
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
      items = jsonObjects(json['items'] ?? []);
  final String id, code, status, paymentStatus, type;
  final String fulfillmentMode;
  final String? branchId;
  final String? cashierName;
  final String? tableId, sessionId, tableCode, cashierId, customerId, note;
  final int amount;
  final int? originalAmount, discountAmount;
  final DateTime createdAt;
  final DateTime? deliveredAt;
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
