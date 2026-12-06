import 'main_operations.dart';
import 'session_bill_view.dart';
import 'table_model.dart';
import '../utils/payment_checkout_urls.dart';
import '../utils/vietqr_payload.dart';

int _vnd(Object? value) {
  if (value is! num || !value.isFinite || value < 0 || value != value.round()) {
    throw const FormatException('Số tiền hóa đơn không hợp lệ.');
  }
  return value.toInt();
}

class SessionBillPayment {
  SessionBillPayment.fromJson(JsonObject json)
    : id = json['id'] as String,
      method = json['method'] as String,
      status = json['status'] as String,
      reference = json['transactionRef'] as String,
      providerCode = json['providerCode'] as String?,
      cashierId = json['cashierUserId'] as String?,
      checkoutUrl = json['checkoutUrl'] as String?,
      bankQrPayload = json['bankQrPayload'] as String?,
      bankQrFormat = json['bankQrFormat'] as String?,
      released = json['released'] == true,
      expiresAt = DateTime.tryParse(
        json['expiresAtUtc']?.toString() ?? '',
      )?.toLocal(),
      amount = _vnd(json['amount']),
      tendered = json['amountTendered'] == null
          ? null
          : _vnd(json['amountTendered']),
      change = json['change'] == null ? null : _vnd(json['change']),
      paidAt = DateTime.tryParse(
        json['paidAtUtc']?.toString() ?? '',
      )?.toLocal() {
    if (!{'Cash', 'QR', 'Transfer'}.contains(method) ||
        !{'PENDING', 'SUCCEEDED', 'FAILED'}.contains(status)) {
      throw const FormatException('Trạng thái giao dịch chưa được hỗ trợ.');
    }
    if (method == 'QR' &&
        providerCode != null &&
        !{'Mock', 'PayOS'}.contains(providerCode)) {
      throw const FormatException('Nhà cung cấp Bill QR chưa được hỗ trợ.');
    }
    if (providerCode == 'PayOS' &&
        checkoutUrl != null &&
        !isPayOsCheckoutUrl(checkoutUrl!)) {
      throw const FormatException('Địa chỉ thanh toán payOS không hợp lệ.');
    }
    if (method == 'Cash' &&
        tendered != null &&
        change != null &&
        (tendered! < amount || change != tendered! - amount)) {
      throw const FormatException(
        'Tiền khách đưa/tiền thối không khớp giao dịch.',
      );
    }
  }
  final String id, method, status, reference;
  final String? cashierId, providerCode;
  final String? checkoutUrl;

  /// The bank (VietQR) payload of a pending payOS attempt. Additive: [checkoutUrl] keeps its meaning.
  final String? bankQrPayload, bankQrFormat;

  /// A payOS QR staff cancelled after payOS confirmed it held no money: the bill may be collected another way.
  final bool released;

  /// A payOS attempt that failed before any payment link existed (payOS could not be reached). No customer can have paid it, but the
  /// Backend still holds the bill for it (409 `payment.online_pending` on every method) and only a PENDING QR can be cancelled, so the
  /// bill is not collectible until the Backend lets go; the screen says so instead of offering buttons that are refused.
  bool get neverLinked =>
      status == 'FAILED' && checkoutUrl == null && bankQrPayload == null;

  /// When a pending payOS QR stops being payable.
  final DateTime? expiresAt;
  final int amount;
  final int? tendered, change;
  final DateTime? paidAt;

  /// How the cashier says it: cash, QR or bank transfer.
  String get methodLabel => switch (method) {
    'Cash' => 'Tiền mặt',
    'QR' => 'QR',
    'Transfer' => 'Chuyển khoản',
    _ => method,
  };

  /// A pending payOS QR whose time ran out: it can no longer be scanned, but it still blocks cash until it is cancelled.
  bool get qrExpired =>
      providerCode == 'PayOS' &&
      status == 'PENDING' &&
      expiresAt != null &&
      !expiresAt!.isAfter(DateTime.now());

  /// The QR a banking app can scan, only while this payOS attempt is pending and it matches [amount]; otherwise null.
  String? get verifiedBankQr =>
      providerCode == 'PayOS' &&
          status == 'PENDING' &&
          bankQrFormat == vietQrFormat &&
          (expiresAt == null || expiresAt!.isAfter(DateTime.now())) &&
          isVietQrPayload(bankQrPayload, amount: amount)
      ? bankQrPayload
      : null;
}

class SessionBillReceiptLine {
  SessionBillReceiptLine.fromJson(JsonObject json)
    : orderCode = json['orderCode'] as String,
      name = json['name'] as String,
      options = json['options'] as String,
      note = json['note'] as String?,
      quantity = json['quantity'] as int,
      unitPrice = _vnd(json['unitPrice']),
      total = _vnd(json['total']) {
    if (quantity <= 0 || total != quantity * unitPrice) {
      throw const FormatException('Dòng hóa đơn không hợp lệ.');
    }
  }
  final String orderCode, name, options;
  final String? note;
  final int quantity, unitPrice, total;
}

/// Financial truth comes from Payments; Ordering aggregates never become PAID here.
class SessionBackendBill {
  SessionBackendBill.fromJson(JsonObject json)
    : id = json['id'] as String,
      sessionId = json['sessionId'] as String,
      branchId = json['branchId'] as String,
      status = json['status'] as String,
      fingerprint = json['fingerprint'] as String,
      needsReconciliation = json['needsReconciliation'] as bool,
      orderingAcknowledged = json['orderingAcknowledged'] as bool,
      testProvider = json['providerIsTest'] as bool? ?? false,
      qrAvailable = json['qrAvailable'] as bool? ?? false,
      qrProviderCode = json['qrProviderCode'] as String?,
      payment = json['payment'] == null
          ? null
          : SessionBillPayment.fromJson(jsonObject(json['payment'])),
      quote = Map.unmodifiable(jsonObject(json['quote'])) {
    if (!{'DRAFT', 'UNPAID', 'PAID', 'CLOSED'}.contains(status) ||
        quote['sessionId'] != sessionId ||
        quote['branchId'] != branchId ||
        quote['fingerprint'] != fingerprint ||
        fingerprint.length != 64) {
      throw const FormatException('Hóa đơn không khớp phiên hoặc chi nhánh.');
    }
    total = _vnd(quote['total']);
    if (qrProviderCode != null && !{'Mock', 'PayOS'}.contains(qrProviderCode)) {
      throw const FormatException('Chưa xác minh nhà cung cấp QR của Bill.');
    }
    subtotal = _vnd(quote['subtotal']);
    discount = _vnd(quote['discount']);
    tax = _vnd(quote['tax']);
    serviceFee = _vnd(quote['serviceFee']);
    if (subtotal - discount + tax + serviceFee != total) {
      throw const FormatException('Các khoản tiền chưa khớp.');
    }
    if (quote.containsKey('manualDiscountReviewRequired') &&
        quote['manualDiscountReviewRequired'] is! bool) {
      throw const FormatException('Chưa xác minh được điều kiện giảm giá.');
    }
    if (quote.containsKey('orderCancellationPending') &&
        quote['orderCancellationPending'] is! bool) {
      throw const FormatException('Chưa xác minh được yêu cầu hủy đơn.');
    }
    lines = List.unmodifiable(
      jsonObjects(quote['lines']).map(SessionBillReceiptLine.fromJson),
    );
    if (lines.isEmpty ||
        lines.fold(0, (sum, line) => sum + line.total) != subtotal) {
      throw const FormatException('Danh sách món chưa khớp hóa đơn.');
    }
    if ((status == 'PAID' || status == 'CLOSED') &&
        (payment == null ||
            payment!.status != 'SUCCEEDED' ||
            payment!.amount != total ||
            payment!.paidAt == null)) {
      throw const FormatException('Chưa có bằng chứng thanh toán hợp lệ.');
    }
  }
  final String id, sessionId, branchId, status, fingerprint;
  final String? qrProviderCode;
  String get effectiveQrProvider =>
      payment?.providerCode ?? qrProviderCode ?? 'Mock';
  bool get qrIsTest =>
      testProvider ||
      (effectiveQrProvider == 'Mock' &&
          (qrAvailable || payment?.method == 'QR'));
  final bool needsReconciliation,
      orderingAcknowledged,
      testProvider,
      qrAvailable;
  final SessionBillPayment? payment;
  final JsonObject quote;
  late final int total, subtotal, discount, tax, serviceFee;
  late final List<SessionBillReceiptLine> lines;
  bool get paid =>
      (status == 'PAID' || status == 'CLOSED') && !needsReconciliation;
  bool get pending => payment?.status == 'PENDING';
  bool get discountReviewRequired =>
      quote['manualDiscountReviewRequired'] == true;
  bool get canCollect =>
      !paid &&
      !pending &&
      !needsReconciliation &&
      !discountReviewRequired &&
      (payment?.providerCode != 'PayOS' || payment!.released) &&
      quote['orderCancellationPending'] != true &&
      total > 0;
  bool get canAdd => status == 'DRAFT';
  bool matchesRounds(TableModel table) {
    final active = {
      for (final round in table.orders.where((r) => !r.isCancelled))
        round.code: round.amount,
    };
    final rounds = jsonObjects(quote['orders']);
    return rounds.length == active.length &&
        rounds.every(
          (round) => active[round['orderCode']] == _vnd(round['amount']),
        );
  }

  List<SessionBillLine> displayLines(TableModel table) => [
    for (final line in lines)
      (
        order:
            table.orders.where((r) => r.code == line.orderCode).firstOrNull ??
            TableOrderRound(
              code: line.orderCode,
              orderedAt: '',
              itemCount: line.quantity,
              barStatus: BarOrderStatus.waiting,
              amount: line.total,
            ),
        item: OrderItem(
          name: line.name,
          quantity: line.quantity,
          unitPrice: line.unitPrice,
          options: line.options,
          note: line.note,
          status: OrderItemStatus.waiting,
          statusKnown: false,
        ),
      ),
  ];
  String get label => needsReconciliation
      ? 'Cần đối soát'
      : switch (status) {
          'PAID' => 'Đã thanh toán',
          'CLOSED' => 'Đã đóng hóa đơn',
          _ => pending ? 'Chờ xác nhận thanh toán' : 'Chưa thanh toán',
        };
  SessionBillAmounts get amounts => SessionBillAmounts(
    subtotal: subtotal,
    discount: discount,
    tax: tax,
    serviceFee: serviceFee,
    total: total,
    paid: paid ? total : null,
    due: needsReconciliation
        ? null
        : paid
        ? 0
        : total,
  );
}
