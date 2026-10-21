import '../models/demo_table_repository.dart';
import '../models/order_creation_models.dart';
import '../models/table_model.dart';
import 'demo_session_repository.dart';

abstract interface class OrderRepository {
  Future<OrderSubmissionResult> submit({
    required String tableCode,
    required int guestCount,
    required List<CartItem> items,
    required String requestId,
  });
}

class MockOrderRepository implements OrderRepository {
  MockOrderRepository({DemoTableRepository? tables})
    : _tables = tables ?? DemoTableRepository.instance;

  final DemoTableRepository _tables;
  final Map<String, OrderSubmissionResult> _completedRequests = {};
  static var _nextOrderNumber = 901;
  bool failNextSubmission = false;

  @override
  Future<OrderSubmissionResult> submit({
    required String tableCode,
    required int guestCount,
    required List<CartItem> items,
    required String requestId,
  }) async {
    if (_completedRequests[requestId] case final completed?) return completed;
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (failNextSubmission) {
      failNextSubmission = false;
      throw const OrderSubmissionException(
        'Không thể gửi đơn đến Bar. Vui lòng thử lại.',
      );
    }
    final table = _tables.findByCode(tableCode);
    if (table == null || table.status == TableStatus.cleaning) {
      throw const OrderSubmissionException('Bàn không hợp lệ để tạo order.');
    }
    if (items.isEmpty || items.any((item) => !item.product.available)) {
      throw const OrderSubmissionException(
        'Giỏ hàng có món không hợp lệ hoặc đã tạm hết.',
      );
    }
    if (table.status == TableStatus.vacant &&
        (guestCount < 1 || guestCount > table.seatCount)) {
      throw const OrderSubmissionException(
        'Số khách không phù hợp sức chứa của bàn.',
      );
    }

    final orderCode = '#BK-${_nextOrderNumber++}';
    final now = DateTime.now();
    final order = TableOrderRound(
      code: orderCode,
      itemCount: items.fold(0, (sum, item) => sum + item.quantity),
      barStatus: BarOrderStatus.waiting,
      amount: items.fold(0, (sum, item) => sum + item.totalPrice),
      orderedAt:
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      orderedBy: DemoSessionRepository.instance.session?.staffName,
      sentToBarAt:
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      items: [
        for (final item in items)
          OrderItem(
            name: item.product.name,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            options: _options(item),
            status: OrderItemStatus.waiting,
            note: item.note.trim().isEmpty ? null : item.note.trim(),
          ),
      ],
    );
    if (!_tables.saveSubmittedOrder(
      tableCode: tableCode,
      guestCount: guestCount,
      order: order,
    )) {
      throw const OrderSubmissionException('Không thể cập nhật dữ liệu bàn.');
    }
    final result = OrderSubmissionResult(
      orderCode: orderCode,
      tableCode: tableCode,
    );
    _completedRequests[requestId] = result;
    return result;
  }

  static String _options(CartItem item) {
    final parts = <String>['Size ${item.size.name}'];
    if (item.sugar != null) parts.add('${item.sugar} đường');
    if (item.ice != null) parts.add(item.ice!);
    if (item.toppings.isNotEmpty) {
      parts.add(
        'Topping: ${item.toppings.map((e) => '${e.topping.name} x${e.quantity}').join(', ')}',
      );
    }
    return parts.join(' · ');
  }
}

class OrderSubmissionException implements Exception {
  const OrderSubmissionException(this.message);
  final String message;
  @override
  String toString() => message;
}
