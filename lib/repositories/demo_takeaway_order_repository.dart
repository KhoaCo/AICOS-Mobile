import 'package:flutter/foundation.dart';

import '../models/order_creation_models.dart';
import '../models/table_model.dart';
import '../models/takeaway_order.dart';

class DemoTakeawayOrderRepository extends ChangeNotifier {
  DemoTakeawayOrderRepository._()
    : _orders = List.of(DemoTakeawayOrders.initialOrders);

  static final instance = DemoTakeawayOrderRepository._();

  final List<TakeawayOrder> _orders;
  var _nextOrderNumber = 904;
  var _nextPickupNumber = 15;

  List<TakeawayOrder> get orders => List.unmodifiable(_orders);

  Future<TakeawayOrder> submit({
    required String customerName,
    required List<CartItem> items,
  }) async {
    if (items.isEmpty || items.any((item) => !item.product.available)) {
      throw const TakeawayOrderException(
        'Giỏ hàng có món không hợp lệ hoặc đã tạm hết.',
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    final now = DateTime.now();
    final order = TakeawayOrder(
      code: 'MV-${_nextOrderNumber++}',
      customerName: customerName.trim().isEmpty
          ? 'Khách lẻ'
          : customerName.trim(),
      pickupCode: 'A${_nextPickupNumber++}',
      orderedAt:
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      barStatus: BarOrderStatus.waiting,
      items: [
        for (final item in items) '${item.product.name} x${item.quantity}',
      ],
      totalAmount: items.fold(0, (total, item) => total + item.totalPrice),
    );
    _orders.insert(0, order);
    notifyListeners();
    return order;
  }

  void resetDemoData() {
    _orders
      ..clear()
      ..addAll(DemoTakeawayOrders.initialOrders);
    _nextOrderNumber = 904;
    _nextPickupNumber = 15;
    notifyListeners();
  }
}

class TakeawayOrderException implements Exception {
  const TakeawayOrderException(this.message);

  final String message;

  @override
  String toString() => message;
}
