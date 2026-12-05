// Customer pre-order (pickup) models. Money is whole VND (int). Times are local on the phone (the Backend sends UTC).
// The stage is derived from the Backend order/payment status; no new status exists on the server.

/// One pickup slot of a branch for a day, as the Backend reports it.
class PickupSlot {
  const PickupSlot({
    required this.start,
    required this.end,
    required this.capacity,
    required this.booked,
    required this.locked,
    required this.available,
  });
  final DateTime start, end;
  final int capacity, booked;

  /// Past the cut-off: no new order, even when places are left.
  final bool locked;

  /// The server's verdict. The app never decides on its own that a slot is free.
  final bool available;

  int get remaining => (capacity - booked).clamp(0, capacity);
  bool get full => remaining == 0;
}

/// The slots of one day plus the rules the Backend applied.
class PickupSlots {
  const PickupSlots({
    required this.branchId,
    required this.day,
    required this.slotMinutes,
    required this.cutoffMinutes,
    required this.slots,
  });
  final String branchId;
  final DateTime day;
  final int slotMinutes, cutoffMinutes;
  final List<PickupSlot> slots;

  /// The first slot the server says can be booked ("Sớm nhất").
  PickupSlot? get earliest {
    for (final slot in slots) {
      if (slot.available) return slot;
    }
    return null;
  }
}

/// One line of a pickup order or of the order being placed. [optionIds] are Backend option ids.
class PickupLine {
  const PickupLine({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.optionLabels = const [],
    this.optionIds = const [],
    this.note = '',
  });
  final String productId, name, note;
  final int quantity, unitPrice;
  final List<String> optionLabels, optionIds;
  int get total => quantity * unitPrice;
}

enum PickupPayment { unpaid, paid, refunded }

/// What the customer sees. Payment and preparation are separate lines on screen; this is the preparation/lifecycle line.
enum PickupStage {
  /// Placed, waiting for the money; the slot is held until the payment deadline.
  awaitingPayment,

  /// The hold ran out (or the customer cancelled) before payment: nothing was taken, the slot is released.
  expired,

  /// Paid and accepted by the shop; not started yet.
  confirmed,
  preparing,

  /// Made and waiting at the counter. Not the same as received.
  ready,

  /// Staff handed it over. Only staff can set this.
  collected,
  noShow,
  unfulfillable,
  cancelled,

  /// Cancelled after paying: the shop handles the refund; the app only shows it.
  refundPending,

  /// A status this app does not know: shown as "đang cập nhật", never guessed.
  unknown,
}

extension PickupStageInfo on PickupStage {
  String get label => switch (this) {
    PickupStage.awaitingPayment => 'Chờ thanh toán',
    PickupStage.expired => 'Hết hạn giữ chỗ',
    PickupStage.confirmed => 'Quán đã xác nhận',
    PickupStage.preparing => 'Đang pha chế',
    PickupStage.ready => 'Đã pha xong, mời đến nhận',
    PickupStage.collected => 'Đã nhận món',
    PickupStage.noShow => 'Quá giờ, chi nhánh đã đóng đơn',
    PickupStage.unfulfillable => 'Quán không làm được đơn',
    PickupStage.cancelled => 'Đã hủy',
    PickupStage.refundPending => 'Đã hủy, đang xử lý hoàn tiền',
    PickupStage.unknown => 'Đang cập nhật',
  };

  /// Still going: the customer may still pay, wait or collect.
  bool get active => switch (this) {
    PickupStage.awaitingPayment ||
    PickupStage.confirmed ||
    PickupStage.preparing ||
    PickupStage.ready => true,
    _ => false,
  };

  /// What the customer should do now.
  String get guidance => switch (this) {
    PickupStage.awaitingPayment =>
      'Thanh toán trước hạn để giữ chỗ. Quá hạn đơn sẽ tự hủy.',
    PickupStage.expired => 'Đơn đã hủy, chưa thu tiền. Bạn có thể đặt lại.',
    PickupStage.confirmed => 'Quán sẽ bắt đầu pha gần đến giờ hẹn.',
    PickupStage.preparing => 'Quán đang pha món cho bạn.',
    PickupStage.ready =>
      'Đến đúng chi nhánh và đưa mã đơn cho nhân viên để nhận món.',
    PickupStage.collected => 'Cảm ơn bạn đã ghé quán.',
    PickupStage.noShow =>
      'Đơn đã đóng vì quá thời gian chờ. Liên hệ chi nhánh nếu cần hỗ trợ.',
    PickupStage.unfulfillable =>
      'Quán không thể làm đơn này. Liên hệ chi nhánh để được hỗ trợ.',
    PickupStage.cancelled => 'Đơn đã hủy.',
    PickupStage.refundPending =>
      'Chi nhánh đang xử lý hoàn tiền. Liên hệ chi nhánh nếu cần hỗ trợ.',
    PickupStage.unknown => 'Vui lòng kéo để làm mới.',
  };
}

class PickupOrder {
  const PickupOrder({
    required this.id,
    required this.code,
    required this.branchId,
    required this.slotStart,
    required this.lines,
    required this.total,
    required this.payment,
    required this.stage,
    required this.createdAt,
    this.branchName,
    this.paymentDueAt,
    this.note = '',
    this.operationKey = '',
    this.discount = 0,
    this.promotionCode,
  });
  final String id, code, branchId, note, operationKey;
  final String? branchName;

  /// What the voucher [promotionCode] took off; [total] is already after it.
  final int discount;
  final String? promotionCode;
  int get subtotal => total + discount;
  final DateTime slotStart, createdAt;

  /// When the held slot is released if the money has not arrived. Null once paid or closed.
  final DateTime? paymentDueAt;
  final List<PickupLine> lines;
  final int total;
  final PickupPayment payment;
  final PickupStage stage;

  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);
  bool get canPay => stage == PickupStage.awaitingPayment;

  /// Only an order that is not paid can be cancelled from the app: a paid one starts a refund the shop must handle.
  bool get canCancel => stage == PickupStage.awaitingPayment;

  PickupOrder copyWith({
    PickupPayment? payment,
    PickupStage? stage,
    DateTime? paymentDueAt,
    bool clearDue = false,
    String? branchName,
  }) => PickupOrder(
    id: id,
    code: code,
    branchId: branchId,
    slotStart: slotStart,
    lines: lines,
    total: total,
    payment: payment ?? this.payment,
    stage: stage ?? this.stage,
    createdAt: createdAt,
    branchName: branchName ?? this.branchName,
    paymentDueAt: clearDue ? null : paymentDueAt ?? this.paymentDueAt,
    note: note,
    operationKey: operationKey,
    discount: discount,
    promotionCode: promotionCode,
  );
}

enum PickupAttemptState { pending, confirmed, failed, cancelled, unknown }

/// An online payment attempt for one pickup order. [testOnly] marks the Demo/mock QR: it is never a real payment.
///
/// [qrContent] is only ever something a banking app can scan (the VietQR payload of a real attempt, or the Demo test code).
/// [paymentUrl] is the provider's web checkout page: it is a link to open or copy, never drawn as a QR (banks reject it as "invalid QR").
class PickupPaymentAttempt {
  const PickupPaymentAttempt({
    required this.orderId,
    required this.state,
    required this.amount,
    this.qrContent,
    this.paymentUrl,
    this.paymentId,
    this.expiresAt,
    this.testOnly = false,
  });
  final String orderId;
  final PickupAttemptState state;
  final int amount;
  final String? qrContent;
  final String? paymentUrl;

  /// The Payment service's id of this attempt: what the app asks the provider about when the webhook is late.
  final String? paymentId;
  final DateTime? expiresAt;
  final bool testOnly;
}

/// What the pickup repository can really do. The UI shows "chưa khả dụng" for what is off, never a fake success.
class PickupCapabilities {
  const PickupCapabilities({
    this.browseSlots = false,
    this.viewOrders = false,
    this.create = false,
    this.pay = false,
    this.cancel = false,
  });

  /// Demo: everything.
  const PickupCapabilities.all()
    : browseSlots = true,
      viewOrders = true,
      create = true,
      pay = true,
      cancel = true;

  /// Real Backend before the money policy is approved: real slots and real orders can be read, nothing is created.
  const PickupCapabilities.readOnly()
    : browseSlots = true,
      viewOrders = true,
      create = false,
      pay = false,
      cancel = false;

  final bool browseSlots, viewOrders, create, pay, cancel;
}
