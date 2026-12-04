import '../../models/customer/pickup_models.dart';

/// What the app sends to place a pickup order. Prices are never sent: the server takes them from the menu.
class PickupSubmission {
  const PickupSubmission({
    required this.branchId,
    required this.slotStart,
    required this.lines,
    required this.operationKey,
    this.note = '',
    this.promotionCode = '',
  });
  final String branchId, operationKey, note;

  /// The voucher the member picked, '' for none (same field as the web's `POST /orders/pickup`).
  final String promotionCode;
  final DateTime slotStart;
  final List<PickupLine> lines;

  /// Identifies the payload, so the same key is never reused for a different order.
  String get signature => [
    branchId,
    slotStart.toUtc().toIso8601String(),
    note.trim(),
    promotionCode,
    for (final line in lines)
      '${line.productId}x${line.quantity}[${([...line.optionIds]..sort()).join(',')}]${line.note.trim()}',
  ].join('|');
}

/// Client contract of the Customer pre-order (pickup). The Demo class is local only; the Main adapter reads real slots and orders and
/// refuses to create or pay until the money policy is approved (docs/CUSTOMER_PICKUP_PREORDER_PLAN.md).
abstract interface class PickupRepository {
  PickupCapabilities get capabilities;

  /// True when [findByKey] can tell whether an order exists for a key. When false, a lost answer is recovered by sending the same request
  /// again with the same key and payload: the server answers with the same order, never a second one.
  bool get supportsKeyLookup;

  /// Slots of [branchId] for [day] (local date). Needs a signed-in customer.
  Future<PickupSlots> slots(String branchId, DateTime day);

  /// Idempotent per [PickupSubmission.operationKey]. The same key with another payload is refused, never answered with the old order.
  Future<PickupOrder> createOrder(PickupSubmission submission);

  /// Looks an order up by its key after a timeout, so a lost answer never produces a second order. Null when the server never saw it.
  Future<PickupOrder?> findByKey(String operationKey);

  Future<List<PickupOrder>> myOrders();
  Future<PickupOrder> order(String id);

  /// Starts (or returns the open) online payment attempt of an unpaid order. The order only becomes paid when the server says so.
  Future<PickupPaymentAttempt> startPayment(String orderId);
  Future<PickupPaymentAttempt?> paymentAttempt(String orderId);

  /// Like [paymentAttempt], but first asks the provider (through the Payment service) whether the transfer arrived, so a late or lost
  /// webhook never leaves a paid order shown as unpaid. A failed query returns what is already known; nothing is guessed.
  Future<PickupPaymentAttempt?> verifyPayment(String orderId);

  /// Cancels an unpaid order and releases its slot.
  Future<PickupOrder> cancel(String orderId);
}
