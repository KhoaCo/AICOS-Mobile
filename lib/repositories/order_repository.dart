import '../models/order_creation_models.dart';

abstract interface class OrderRepository {
  Future<OrderSubmissionResult> submit({
    required String tableCode,
    required int guestCount,
    required List<CartItem> items,
    required String requestId,
  });
}

class OrderSubmissionException implements Exception {
  const OrderSubmissionException(this.message);

  final String message;

  @override
  String toString() => message;
}
