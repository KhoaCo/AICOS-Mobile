import 'order_creation_models.dart';

class OrderDraft {
  const OrderDraft({
    required this.tableCode,
    required this.guestCount,
    required this.items,
    required this.updatedAt,
    this.requestId,
    this.requestSignature,
    this.customerName,
  });

  final String tableCode;
  final int guestCount;
  final List<CartItem> items;
  final DateTime updatedAt;
  final String? requestId, requestSignature;
  final String? customerName;
}
