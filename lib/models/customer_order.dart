/// Orders seen by a guest or a member (`GET /api/v1/orders/mine`, `GET /api/v1/orders/qr/orders`).
library;

enum CustomerOrderType { dineIn, takeaway }

/// Backend order states as the customer reads them.
enum CustomerOrderStatus {
  pendingPayment,
  waiting,
  preparing,
  ready,
  completed,
  cancelled,
  unfulfillable,
  noShow,
}

extension CustomerOrderStatusLabel on CustomerOrderStatus {
  String get label => switch (this) {
    CustomerOrderStatus.pendingPayment => 'Chờ thanh toán',
    CustomerOrderStatus.waiting => 'Chờ pha chế',
    CustomerOrderStatus.preparing => 'Đang pha',
    CustomerOrderStatus.ready => 'Sẵn sàng',
    CustomerOrderStatus.completed => 'Hoàn tất',
    CustomerOrderStatus.cancelled => 'Đã hủy',
    CustomerOrderStatus.unfulfillable => 'Không làm được',
    CustomerOrderStatus.noShow => 'Không đến nhận',
  };

  bool get isOpen => switch (this) {
    CustomerOrderStatus.pendingPayment ||
    CustomerOrderStatus.waiting ||
    CustomerOrderStatus.preparing ||
    CustomerOrderStatus.ready => true,
    _ => false,
  };

  /// A member cancels while the bar has not started the order.
  bool get cancellable =>
      this == CustomerOrderStatus.pendingPayment ||
      this == CustomerOrderStatus.waiting;
}

enum CustomerPaymentStatus { unpaid, paid, refunded }

class CustomerOrderLine {
  const CustomerOrderLine({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.options = const [],
  });

  final String name;
  final int quantity;
  final int unitPrice;

  /// "Size M", "50% đường", "Trân châu"...
  final List<String> options;

  int get total => unitPrice * quantity;
}

class CustomerOrder {
  const CustomerOrder({
    required this.id,
    required this.orderCode,
    required this.type,
    required this.status,
    required this.paymentStatus,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.createdAt,
    required this.branchName,
    this.tableCode,
    this.pickupAt,
    this.voucherCode,
    this.cancelReason,
    this.refundNote,
    this.rated = false,
  });

  final String id;

  /// "ORD-20261119-66CAF8"; shown short as "#66CAF8".
  final String orderCode;
  final CustomerOrderType type;
  final CustomerOrderStatus status;
  final CustomerPaymentStatus paymentStatus;
  final List<CustomerOrderLine> lines;
  final int subtotal;
  final int discount;
  final DateTime createdAt;
  final String branchName;
  final String? tableCode;
  final DateTime? pickupAt;
  final String? voucherCode;
  final String? cancelReason;
  final String? refundNote;
  final bool rated;

  int get total => subtotal - discount;
  String get shortCode => '#${orderCode.split('-').last}';
  String get title => lines.isEmpty
      ? shortCode
      : '${lines.first.name}${lines.length > 1 ? ' +${lines.length - 1}' : ''}';

  CustomerOrder copyWith({
    CustomerOrderStatus? status,
    CustomerPaymentStatus? paymentStatus,
    String? cancelReason,
    String? refundNote,
    bool? rated,
  }) => CustomerOrder(
    id: id,
    orderCode: orderCode,
    type: type,
    status: status ?? this.status,
    paymentStatus: paymentStatus ?? this.paymentStatus,
    lines: lines,
    subtotal: subtotal,
    discount: discount,
    createdAt: createdAt,
    branchName: branchName,
    tableCode: tableCode,
    pickupAt: pickupAt,
    voucherCode: voucherCode,
    cancelReason: cancelReason ?? this.cancelReason,
    refundNote: refundNote ?? this.refundNote,
    rated: rated ?? this.rated,
  );
}

/// Payment methods offered at checkout (`GET /api/v1/payments/merchant-settings/available?branchId=`).
enum CustomerPayMethod { mock, payOs, momo, zaloPay }

extension CustomerPayMethodLabel on CustomerPayMethod {
  /// `providerCode` of `POST /api/v1/payments/transactions`.
  String get providerCode => switch (this) {
    CustomerPayMethod.mock => 'Mock',
    CustomerPayMethod.payOs => 'PayOS',
    CustomerPayMethod.momo => 'Momo',
    CustomerPayMethod.zaloPay => 'ZaloPay',
  };

  String get label => switch (this) {
    CustomerPayMethod.mock => 'Cổng thử nghiệm',
    CustomerPayMethod.payOs => 'Chuyển khoản VietQR (payOS)',
    CustomerPayMethod.momo => 'Ví MoMo',
    CustomerPayMethod.zaloPay => 'ZaloPay',
  };
}

/// The bill of a paid order. In the demo it is simulated; with the Backend it comes from the payment transaction
/// (`POST /api/v1/payments/transactions` then `/query`), so Mobile can show and later print it.
class PaymentReceipt {
  const PaymentReceipt({
    required this.paymentId,
    required this.transactionRef,
    required this.order,
    required this.method,
    required this.amount,
    required this.paidAt,
    this.simulated = true,
  });

  final String paymentId;
  final String transactionRef;
  final CustomerOrder order;
  final CustomerPayMethod method;
  final int amount;
  final DateTime paidAt;

  /// True while the payment comes from the demo gateway, not a real provider.
  final bool simulated;
}

/// What the customer gives to cancel a paid order (`POST /api/v1/orders/{id}/cancel`).
class CancelRequest {
  const CancelRequest({
    required this.reason,
    this.bankName,
    this.bankAccountNumber,
    this.bankAccountHolder,
  });

  final String reason;
  final String? bankName;
  final String? bankAccountNumber;
  final String? bankAccountHolder;
}
