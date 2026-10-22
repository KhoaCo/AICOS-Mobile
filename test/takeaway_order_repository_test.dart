import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/demo_takeaway_order_repository.dart';
import 'package:aicos_mobile/repositories/mock_product_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final repository = DemoTakeawayOrderRepository.instance;

  tearDown(repository.resetDemoData);

  test(
    'creates a counter-pickup order without a table or delivery address',
    () async {
      final product = const MockProductRepository().products.first;
      final order = await repository.submit(
        customerName: 'Anh Nam',
        items: [
          CartItem(
            id: 'cart_1',
            product: product,
            size: product.sizes.first,
            quantity: 2,
            toppings: const [],
          ),
        ],
      );

      expect(order.code, 'MV-904');
      expect(order.pickupCode, 'A15');
      expect(order.customerName, 'Anh Nam');
      expect(order.totalAmount, product.price * 2);
      expect(repository.orders.first, same(order));
      expect(repository.orders.length, 4);
    },
  );
}
