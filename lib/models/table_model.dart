enum TableArea { groundFloor, firstFloor, balcony }

enum TableStatus { vacant, occupied, cleaning }

enum BarOrderStatus { waiting, preparing, completed }

enum BillPrintStatus { notIssued, printing, succeeded, failed }

enum PaymentStatus { unpaid, awaitingConfirmation, paid, closed }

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
}

class TableOrderRound {
  const TableOrderRound({
    required this.code,
    required this.itemCount,
    required this.barStatus,
    required this.amount,
    required this.orderedAt,
    this.items = const [],
    this.bill,
  });

  final String code;
  final int itemCount;
  final BarOrderStatus barStatus;
  final int amount;
  final String orderedAt;
  final List<OrderItem> items;
  final TableBill? bill;
}

class OrderItem {
  const OrderItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.options,
    required this.statusLabel,
    this.note,
  });

  final String name;
  final int quantity;
  final int unitPrice;
  final String options;
  final String statusLabel;
  final String? note;

  int get totalPrice => quantity * unitPrice;
}

class TableModel {
  const TableModel({
    required this.code,
    required this.area,
    required this.status,
    required this.seatCount,
    required this.description,
    this.guestCount = 0,
    this.startedAt,
    this.servedBy,
    this.hasActiveGuestSession = false,
    this.orders = const [],
  });

  final String code;
  final TableArea area;
  final TableStatus status;
  final int seatCount;
  final String description;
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
      code: code,
      area: area,
      status: status ?? this.status,
      seatCount: seatCount,
      description: description ?? this.description,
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

extension BarOrderStatusLabel on BarOrderStatus {
  String get label => switch (this) {
    BarOrderStatus.waiting => 'Chờ pha chế',
    BarOrderStatus.preparing => 'Đang pha chế',
    BarOrderStatus.completed => 'Bar đã hoàn thành',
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
