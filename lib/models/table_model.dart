enum TableArea { groundFloor, firstFloor, balcony }

enum TableStatus { vacant, occupied, cleaning }

enum TableOperationalStatus {
  waitingBar,
  preparing,
  readyToServe,
  paymentPending,
  paid,
  changeRequest,
}

enum BarOrderStatus { waiting, preparing, completed }

enum OrderItemStatus { waiting, preparing, ready, serving, served, cancelled }

enum BillPrintStatus { notIssued, printing, succeeded, failed }

enum PaymentStatus { unpaid, awaitingConfirmation, paid, closed }

enum OrderRecordStatus { active, cancelled }

enum OrderChangeMode {
  direct,
  requestBar,
  requiresApproval,
  permissionOnly,
  locked,
}

class TableBill {
  const TableBill({
    required this.code,
    required this.amount,
    required this.printStatus,
    required this.paymentStatus,
  });

  final String code;
  final int amount;
  final BillPrintStatus printStatus;
  final PaymentStatus paymentStatus;

  TableBill copyWith({
    BillPrintStatus? printStatus,
    PaymentStatus? paymentStatus,
  }) => TableBill(
    code: code,
    amount: amount,
    printStatus: printStatus ?? this.printStatus,
    paymentStatus: paymentStatus ?? this.paymentStatus,
  );
}

class TableOrderRound {
  const TableOrderRound({
    required this.code,
    required this.itemCount,
    required this.barStatus,
    required this.amount,
    required this.orderedAt,
    this.orderedBy,
    this.sentToBarAt,
    this.barCompletedAt,
    this.items = const [],
    this.bill,
    this.sentToBar = true,
    this.recordStatus = OrderRecordStatus.active,
    this.cancellationPending = false,
    this.sourceLabel,
    this.servingLabel,
    this.fulfillmentMode = 'WholeOrder',
    this.createdAt,
    this.readyAt,
    this.deliveredAt,
  });

  final String code;
  final int itemCount;
  final BarOrderStatus barStatus;
  final int amount;
  final String orderedAt;
  final String? orderedBy;
  final String? sentToBarAt;
  final String? barCompletedAt;
  final List<OrderItem> items;
  final TableBill? bill;
  final bool sentToBar;
  final OrderRecordStatus recordStatus;
  final bool cancellationPending;
  final String? sourceLabel, servingLabel;
  final String fulfillmentMode;
  final DateTime? createdAt, readyAt, deliveredAt;

  bool get fullyServed =>
      !isCancelled &&
      items.isNotEmpty &&
      items.fold<int>(0, (sum, item) => sum + item.quantity) == itemCount &&
      items.every(
        (item) => item.statusKnown && item.status == OrderItemStatus.served,
      );

  bool get isCancelled => recordStatus == OrderRecordStatus.cancelled;

  bool get isPaymentLocked =>
      bill?.paymentStatus == PaymentStatus.paid ||
      bill?.paymentStatus == PaymentStatus.closed;

  OrderChangeMode get itemChangeMode {
    if (isCancelled || isPaymentLocked) return OrderChangeMode.locked;
    if (!sentToBar) return OrderChangeMode.direct;
    return switch (barStatus) {
      BarOrderStatus.waiting => OrderChangeMode.requestBar,
      BarOrderStatus.preparing => OrderChangeMode.requiresApproval,
      BarOrderStatus.completed => OrderChangeMode.permissionOnly,
    };
  }

  OrderChangeMode get cancelOrderMode {
    if (isCancelled ||
        isPaymentLocked ||
        barStatus == BarOrderStatus.completed) {
      return OrderChangeMode.locked;
    }
    if (!sentToBar) return OrderChangeMode.direct;
    return switch (barStatus) {
      BarOrderStatus.waiting => OrderChangeMode.requestBar,
      BarOrderStatus.preparing => OrderChangeMode.requiresApproval,
      BarOrderStatus.completed => OrderChangeMode.locked,
    };
  }

  TableOrderRound copyWith({
    int? itemCount,
    BarOrderStatus? barStatus,
    int? amount,
    List<OrderItem>? items,
    TableBill? bill,
    OrderRecordStatus? recordStatus,
  }) => TableOrderRound(
    code: code,
    itemCount: itemCount ?? this.itemCount,
    barStatus: barStatus ?? this.barStatus,
    amount: amount ?? this.amount,
    orderedAt: orderedAt,
    orderedBy: orderedBy,
    sentToBarAt: sentToBarAt,
    barCompletedAt: barCompletedAt,
    items: items ?? this.items,
    bill: bill ?? this.bill,
    sentToBar: sentToBar,
    recordStatus: recordStatus ?? this.recordStatus,
    sourceLabel: sourceLabel,
    servingLabel: servingLabel,
    fulfillmentMode: fulfillmentMode,
    createdAt: createdAt,
    readyAt: readyAt,
    deliveredAt: deliveredAt,
  );
}

class OrderItem {
  const OrderItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.options,
    required this.status,
    this.note,
    this.statusKnown = true,
    this.imageUrl,
  });

  final String name;
  final int quantity;
  final int unitPrice;
  final String options;
  final OrderItemStatus status;
  final String? note;
  final bool statusKnown;
  final String? imageUrl;
  String get displayStatus =>
      statusKnown ? status.label : 'Chưa có tiến độ món';

  int get totalPrice => quantity * unitPrice;

  OrderItem copyWith({
    int? quantity,
    String? options,
    OrderItemStatus? status,
    String? note,
    bool clearNote = false,
  }) => OrderItem(
    name: name,
    quantity: quantity ?? this.quantity,
    unitPrice: unitPrice,
    options: options ?? this.options,
    status: status ?? this.status,
    note: clearNote ? null : note ?? this.note,
    statusKnown: statusKnown,
    imageUrl: imageUrl,
  );
}

class TableModel {
  const TableModel({
    this.id,
    required this.code,
    required this.area,
    required this.status,
    required this.seatCount,
    required this.description,
    this.areaName,
    this.activeSessionId,
    this.guestCount = 0,
    this.startedAt,
    this.servedBy,
    this.hasActiveGuestSession = false,
    this.orders = const [],
  });

  final String? id;
  final String code;
  final TableArea area;
  final TableStatus status;
  final int seatCount;
  final String description;
  final String? areaName;
  final String? activeSessionId;
  final int guestCount;
  final DateTime? startedAt;
  final String? servedBy;
  final bool hasActiveGuestSession;
  final List<TableOrderRound> orders;

  int get totalAmount => orders.fold(0, (total, order) => total + order.amount);

  int get unpaidAmount => orders.fold(0, (total, order) {
    final paymentStatus = order.bill?.paymentStatus;
    final isPaid =
        paymentStatus == PaymentStatus.paid ||
        paymentStatus == PaymentStatus.closed;
    return total + (isPaid ? 0 : order.amount);
  });

  List<TableBill> get bills => [for (final order in orders) ?order.bill];

  Duration? servingDuration([DateTime? now]) {
    if (startedAt == null) return null;
    final duration = (now ?? DateTime.now()).difference(startedAt!);
    return duration.isNegative ? Duration.zero : duration;
  }

  TableModel copyWith({
    TableStatus? status,
    String? description,
    int? guestCount,
    DateTime? startedAt,
    String? servedBy,
    bool? hasActiveGuestSession,
    List<TableOrderRound>? orders,
  }) {
    return TableModel(
      id: id,
      code: code,
      area: area,
      status: status ?? this.status,
      seatCount: seatCount,
      description: description ?? this.description,
      areaName: areaName,
      activeSessionId: activeSessionId,
      guestCount: guestCount ?? this.guestCount,
      startedAt: startedAt ?? this.startedAt,
      servedBy: servedBy ?? this.servedBy,
      hasActiveGuestSession:
          hasActiveGuestSession ?? this.hasActiveGuestSession,
      orders: orders ?? this.orders,
    );
  }
}

extension TableAreaLabel on TableArea {
  String get label => switch (this) {
    TableArea.groundFloor => 'Tầng trệt',
    TableArea.firstFloor => 'Lầu 1',
    TableArea.balcony => 'Ban công',
  };

  String get range => switch (this) {
    TableArea.groundFloor => 'S01 – S10',
    TableArea.firstFloor => 'L01 – L10',
    TableArea.balcony => 'B01 – B10',
  };
}

extension TableStatusLabel on TableStatus {
  String get label => switch (this) {
    TableStatus.vacant => 'Trống',
    TableStatus.occupied => 'Có khách',
    TableStatus.cleaning => 'Chờ dọn',
  };
}

extension TableOperationalStatusLabel on TableOperationalStatus {
  String get label => switch (this) {
    TableOperationalStatus.waitingBar => 'Chờ Bar',
    TableOperationalStatus.preparing => 'Đang pha chế',
    TableOperationalStatus.readyToServe => 'Chờ phục vụ',
    TableOperationalStatus.paymentPending => 'Chờ thanh toán',
    TableOperationalStatus.paid => 'Đã thanh toán',
    TableOperationalStatus.changeRequest => 'Có yêu cầu sửa/hủy',
  };
}

extension BarOrderStatusLabel on BarOrderStatus {
  String get label => switch (this) {
    BarOrderStatus.waiting => 'Chờ pha chế',
    BarOrderStatus.preparing => 'Đang pha chế',
    BarOrderStatus.completed => 'Bar đã hoàn thành',
  };
}

extension OrderItemStatusLabel on OrderItemStatus {
  String get label => switch (this) {
    OrderItemStatus.waiting => 'Chờ Bar',
    OrderItemStatus.preparing => 'Đang pha chế',
    OrderItemStatus.ready => 'Sẵn sàng phục vụ',
    OrderItemStatus.serving => 'Đang phục vụ',
    OrderItemStatus.served => 'Đã phục vụ',
    OrderItemStatus.cancelled => 'Đã hủy',
  };
}

extension BillPrintStatusLabel on BillPrintStatus {
  String get label => switch (this) {
    BillPrintStatus.notIssued => 'Chưa phát hành',
    BillPrintStatus.printing => 'Đang in',
    BillPrintStatus.succeeded => 'In thành công',
    BillPrintStatus.failed => 'In thất bại',
  };
}

extension PaymentStatusLabel on PaymentStatus {
  String get label => switch (this) {
    PaymentStatus.unpaid => 'Chưa thanh toán',
    PaymentStatus.awaitingConfirmation => 'Chờ xác nhận',
    PaymentStatus.paid => 'Đã thanh toán',
    PaymentStatus.closed => 'Đã đóng bill',
  };
}

extension OrderRecordStatusLabel on OrderRecordStatus {
  String get label => switch (this) {
    OrderRecordStatus.active => 'Đang hoạt động',
    OrderRecordStatus.cancelled => 'Đã hủy',
  };
}
