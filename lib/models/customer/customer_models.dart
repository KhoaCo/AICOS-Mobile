import '../order_creation_models.dart';

/// Guest/Customer models. Money is always whole VND (int); order lines are snapshots, never live menu prices.

class CustomerIdentity {
  const CustomerIdentity({
    required this.id,
    required this.displayName,
    required this.email,
    required this.phone,
    required this.tier,
    required this.points,
    this.birthday,
    this.detailsKnown = true,
  });
  final String id, displayName, email, phone, tier;
  final int points;
  final DateTime? birthday;

  /// False when the server could not give the tier and points (the customer service did not answer): the app then shows neither and never a
  /// made-up zero.
  final bool detailsKnown;

  String get initial =>
      displayName.trim().isEmpty ? '?' : displayName.trim()[0].toUpperCase();

  CustomerIdentity copyWith({
    String? displayName,
    String? phone,
    DateTime? birthday,
  }) => CustomerIdentity(
    id: id,
    displayName: displayName ?? this.displayName,
    email: email,
    phone: phone ?? this.phone,
    tier: tier,
    points: points,
    birthday: birthday ?? this.birthday,
    detailsKnown: detailsKnown,
  );
}

/// A coffee brand listed publicly (`GET /identity/public/brands`). One customer account works at every brand; the brand picks the branches,
/// the menu and which member profile (points, vouchers) is used.
class CustomerBrand {
  const CustomerBrand({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.logoUrl,
  });
  final String id, code, name;
  final String? description;

  /// An http(s) link or a `data:image/...;base64,` picture; null when the brand has no logo.
  final String? logoUrl;
}

class CustomerBranch {
  const CustomerBranch({
    required this.id,
    required this.name,
    this.address,
    this.hours,
    this.phone,
  });
  final String id, name;

  /// Null when the Backend has no value: the UI says "Chưa cập nhật" and never invents an address/hours/hotline.
  final String? address, hours, phone;
}

enum TableSessionStatus { open, paid, closed }

/// A table session opened by a valid QR. [checkoutLocked] blocks new orders even while the session is still open.
class TableSession {
  const TableSession({
    required this.id,
    required this.branchId,
    required this.tableCode,
    required this.floorId,
    required this.floorLabel,
    required this.zoneLabel,
    this.status = TableSessionStatus.open,
    this.checkoutLocked = false,
  });
  final String id, branchId, tableCode, floorId, floorLabel, zoneLabel;
  final TableSessionStatus status;
  final bool checkoutLocked;

  bool get acceptsOrders =>
      status == TableSessionStatus.open && !checkoutLocked;

  /// "Tầng trệt · Khu A": only the parts the server really gave (the real Backend gives the area name only, Demo gives floor and zone).
  String get placeLabel => [
    floorLabel,
    zoneLabel,
  ].where((part) => part.trim().isNotEmpty).join(' · ');

  TableSession copyWith({TableSessionStatus? status, bool? checkoutLocked}) =>
      TableSession(
        id: id,
        branchId: branchId,
        tableCode: tableCode,
        floorId: floorId,
        floorLabel: floorLabel,
        zoneLabel: zoneLabel,
        status: status ?? this.status,
        checkoutLocked: checkoutLocked ?? this.checkoutLocked,
      );
}

/// How the app follows the orders of the table. [live]: the server tells the app when something changes. [polling]: that channel is down and
/// the app reads the bill itself every few seconds. [connecting]: opening the channel. [off]: nothing to follow (Demo, no table).
enum LiveStatus { off, connecting, live, polling }

enum QrFailure {
  invalidFormat,
  expired,
  sessionClosed,
  checkoutLocked,
  alreadyPaid,

  /// The Backend knows the table but it cannot take orders right now (`qr.ordering_closed`).
  orderingClosed,

  /// A guest at this table has ordered and not paid yet (`qr.table_has_guest`): only that guest phone can order until the cashier takes the money.
  tableHasGuest,
}

sealed class QrScanResult {
  const QrScanResult();
}

class QrScanOk extends QrScanResult {
  const QrScanOk(this.session, this.branch, {this.brand});
  final TableSession session;
  final CustomerBranch branch;

  /// The brand that owns the table, when the server said which one (Main API). Null in Demo, which has one brand.
  final CustomerBrand? brand;
}

/// Shown when a guest at the table has not paid yet and somebody else scans or orders there.
const kTableHasGuestMessage =
    "Bàn này đang có khách chưa thanh toán. Vui lòng báo thu ngân thanh toán trước rồi quét lại.";

class QrScanFailed extends QrScanResult {
  const QrScanFailed(this.failure);
  final QrFailure failure;

  String get message => switch (failure) {
    QrFailure.invalidFormat =>
      'Mã QR không phải của AICOS hoặc không đọc được.',
    QrFailure.expired => 'Mã QR đã hết hạn. Hãy nhờ nhân viên cấp mã mới.',
    QrFailure.sessionClosed =>
      'Phiên của bàn này đã đóng. Hãy nhờ nhân viên mở lại bàn.',
    QrFailure.checkoutLocked =>
      'Bàn đang trong bước thanh toán nên chưa nhận thêm món.',
    QrFailure.alreadyPaid =>
      'Bàn này đã thanh toán nên chưa thể gọi thêm món. Hãy nhờ nhân viên mở lại bàn.',
    QrFailure.orderingClosed =>
      'Bàn này tạm thời chưa nhận món qua QR. Vui lòng báo nhân viên.',
    QrFailure.tableHasGuest => kTableHasGuestMessage,
  };
}

/// One line of the cart of a table. In the real Backend the cart belongs to the table, not to a phone: everybody sitting there sees and edits
/// the same lines. [lineId] is chosen by the server (same product, note and options = same line).
class SharedCartLine {
  const SharedCartLine({
    required this.lineId,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    this.note = '',
    this.optionIds = const [],
    this.optionLabels = const [],
    this.problem,
  });
  final String lineId, productId, productName, note;
  final int quantity, unitPrice, totalPrice;
  final List<String> optionIds, optionLabels;

  /// Set by the server when this line cannot be ordered right now (for example the product was sold out); such a line is not in the total.
  final String? problem;
}

/// The cart of a table session as the server holds it. [version] identifies exactly this content: it is sent back at checkout to say
/// "this is the cart I reviewed" and the server refuses the order when the cart changed in the meantime.
class SharedCart {
  const SharedCart({
    required this.sessionId,
    required this.lines,
    required this.version,
    required this.total,
    this.hasProblems = false,
  });
  final String sessionId, version;
  final List<SharedCartLine> lines;
  final int total;
  final bool hasProblems;

  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);
  bool get isEmpty => lines.isEmpty;
}

/// Statuses only move forward; [rank] makes duplicate/out-of-order events harmless.
enum GuestOrderStatus { received, preparing, ready, served, cancelled }

extension GuestOrderStatusInfo on GuestOrderStatus {
  String get label => switch (this) {
    GuestOrderStatus.received => 'Đã nhận đơn',
    GuestOrderStatus.preparing => 'Đang pha chế',
    GuestOrderStatus.ready => 'Đã pha xong',
    GuestOrderStatus.served => 'Đã phục vụ',
    GuestOrderStatus.cancelled => 'Đã hủy',
  };
  int get rank => index;
  GuestOrderStatus? get next => switch (this) {
    GuestOrderStatus.received => GuestOrderStatus.preparing,
    GuestOrderStatus.preparing => GuestOrderStatus.ready,
    GuestOrderStatus.ready => GuestOrderStatus.served,
    _ => null,
  };
}

class GuestOrderLine {
  const GuestOrderLine({
    required this.productId,
    required this.name,
    required this.optionLabels,
    required this.note,
    required this.quantity,
    required this.unitPrice,
  });
  final String productId, name, note;
  final List<String> optionLabels;
  final int quantity, unitPrice;
  int get total => quantity * unitPrice;

  factory GuestOrderLine.fromCart(CartItem item) => GuestOrderLine(
    productId: item.product.id,
    name: item.product.name,
    optionLabels: [
      ...item.optionLabels,
      for (final topping in item.toppings)
        '${topping.topping.name} x${topping.quantity}',
    ],
    note: item.note.trim(),
    quantity: item.quantity,
    unitPrice: item.unitPrice,
  );
}

class GuestOrder {
  const GuestOrder({
    required this.id,
    required this.code,
    required this.sessionId,
    required this.round,
    required this.lines,
    required this.createdAt,
    required this.operationKey,
    this.status = GuestOrderStatus.received,
    this.statusTimes = const {},
    this.note = '',
    this.discount = 0,
    this.promotionCode,
  });
  final String id, code, sessionId, operationKey;

  /// Whole-order note the guest typed in the cart ("Ghi chú cho đơn hàng").
  final String note;

  /// What the voucher [promotionCode] took off this round; [total] is after it.
  final int discount;
  final String? promotionCode;
  final int round;
  final List<GuestOrderLine> lines;
  final DateTime createdAt;
  final GuestOrderStatus status;
  final Map<GuestOrderStatus, DateTime> statusTimes;

  int get subtotal => lines.fold(0, (sum, line) => sum + line.total);
  int get total => subtotal - discount;
  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);

  GuestOrder withStatus(GuestOrderStatus next, DateTime at) => GuestOrder(
    id: id,
    code: code,
    sessionId: sessionId,
    round: round,
    lines: lines,
    createdAt: createdAt,
    operationKey: operationKey,
    status: next,
    statusTimes: {...statusTimes, next: at},
    note: note,
    discount: discount,
    promotionCode: promotionCode,
  );
}

enum PaymentMethod { cash, qr }

enum PaymentAttemptState { pending, failed, unknown, confirmed, cancelled }

class PaymentAttempt {
  const PaymentAttempt({
    required this.id,
    required this.method,
    required this.state,
    required this.amount,
    required this.operationKey,
    required this.createdAt,
    this.qrPayload,
    this.message,
  });
  final String id, operationKey;
  final PaymentMethod method;
  final PaymentAttemptState state;
  final int amount;
  final DateTime createdAt;
  final String? qrPayload, message;

  bool get isPending => state == PaymentAttemptState.pending;

  PaymentAttempt copyWith({PaymentAttemptState? state, String? message}) =>
      PaymentAttempt(
        id: id,
        method: method,
        state: state ?? this.state,
        amount: amount,
        operationKey: operationKey,
        createdAt: createdAt,
        qrPayload: qrPayload,
        message: message ?? this.message,
      );
}

/// One aggregated bill per table session, summed from order snapshots (cancelled orders excluded).
class SessionBill {
  const SessionBill({
    required this.sessionId,
    required this.orders,
    this.attempt,
    this.paid = false,
    this.paidAt,
  });
  final String sessionId;
  final List<GuestOrder> orders;
  final PaymentAttempt? attempt;
  final bool paid;
  final DateTime? paidAt;

  int get total => orders
      .where((o) => o.status != GuestOrderStatus.cancelled)
      .fold(0, (sum, o) => sum + o.total);

  /// What vouchers took off the bill (cancelled rounds not counted).
  int get discount => orders
      .where((o) => o.status != GuestOrderStatus.cancelled)
      .fold(0, (sum, o) => sum + o.discount);

  bool get hasPendingPayment => attempt?.isPending == true;
  bool get unservedItems => orders.any(
    (o) =>
        o.status != GuestOrderStatus.served &&
        o.status != GuestOrderStatus.cancelled,
  );
}

enum CustomerNotificationKind { order, promo }

class CustomerNotification {
  const CustomerNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.createdAt,
    this.sessionId,
    this.customerId,
    this.orderId,
    this.orderCode,
    this.isRead = false,
  });
  final String id, title, message;
  final CustomerNotificationKind kind;
  final DateTime createdAt;

  /// Order notifications belong to one session; personal promos to one customer; null both = public.
  final String? sessionId, customerId, orderId;

  /// The code the Backend prints for the order (a member's notification), to find its purchase in the history.
  final String? orderCode;
  final bool isRead;

  CustomerNotification copyWith({bool? isRead}) => CustomerNotification(
    id: id,
    kind: kind,
    title: title,
    message: message,
    createdAt: createdAt,
    sessionId: sessionId,
    customerId: customerId,
    orderId: orderId,
    orderCode: orderCode,
    isRead: isRead ?? this.isRead,
  );
}

class CustomerVoucher {
  const CustomerVoucher({
    required this.id,
    required this.title,
    required this.description,
    required this.code,
    required this.expiresAt,
    this.birthday = false,
  });
  final String id, title, description, code;
  final DateTime expiresAt;
  final bool birthday;
}

class CustomerPastOrder {
  const CustomerPastOrder({
    required this.code,
    required this.branchName,
    required this.date,
    required this.total,
    required this.summary,
  });
  final String code, branchName, summary;
  final DateTime date;
  final int total;
}

/// Where an open order of the signed-in member was placed, in the words the app shows.
enum CustomerLiveKind {
  counter('Tại quầy'),
  takeaway('Mang về'),
  preOrder('Đặt trước'),
  table('Tại bàn');

  const CustomerLiveKind(this.label);
  final String label;
}

/// An order of the signed-in member that is still being made (received, preparing or ready), whoever placed it: the shop at the counter,
/// the app ahead of time, or a table. The status is the one the Backend holds; the app adds nothing of its own.
class CustomerLiveOrder {
  const CustomerLiveOrder({
    required this.id,
    required this.code,
    required this.kind,
    required this.status,
    required this.branchName,
    required this.createdAt,
  });
  final String id, code, branchName;
  final CustomerLiveKind kind;
  final GuestOrderStatus status;
  final DateTime createdAt;
}

class PromoBanner {
  const PromoBanner({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.productId,
  });
  final String id, title, subtitle, icon;
  final String? productId;
}

/// Raised by repositories when a call cannot be completed; the message is already Vietnamese UI text.
/// The answer to a sign-up step that mails a code: where it went, how long it stays valid and how long before another can be asked for.
class SignUpPending {
  const SignUpPending({
    required this.email,
    required this.expiresInSeconds,
    required this.resendAfterSeconds,
  });

  final String email;
  final int expiresInSeconds;
  final int resendAfterSeconds;

  /// A missing or odd number falls back to the Backend defaults (10 minutes, 60 seconds), never to zero.
  factory SignUpPending.fromJson(
    Map<String, dynamic> json,
    String fallbackEmail,
  ) {
    int seconds(Object? v, int fallback) =>
        v is num && v > 0 ? v.toInt() : fallback;
    final email = json['email'];
    return SignUpPending(
      email: email is String && email.isNotEmpty ? email : fallbackEmail,
      expiresInSeconds: seconds(json['expiresInSeconds'], 600),
      resendAfterSeconds: seconds(json['resendAfterSeconds'], 60),
    );
  }
}

class CustomerApiException implements Exception {
  const CustomerApiException(
    this.message, {
    this.outcomeUnknown = false,
    this.code,
  });
  final String message;

  /// The stable Backend error code (for example `qr.cart_changed`) when there is one: the app switches on it, never on the message.
  final String? code;

  /// True when the request may have been applied (timeout / lost ACK): recover before sending anything new.
  final bool outcomeUnknown;
  @override
  String toString() => message;
}
