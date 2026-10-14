import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/mock_order_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tìm kiếm không dấu và lọc danh mục dùng cùng lúc', () {
    final controller = CreateOrderController();
    addTearDown(controller.dispose);

    controller.setQuery('tra sen');
    expect(controller.filteredProducts.single.name, 'Trà Sen Vàng Hạt Sen');

    controller.setCategory(ProductCategory.coffee);
    expect(controller.filteredProducts, isEmpty);
  });

  test('giỏ hàng gộp món có cùng cấu hình và tách cấu hình khác', () {
    final controller = CreateOrderController();
    addTearDown(controller.dispose);
    final product = controller.filteredProducts.first;
    final baseItem = CartItem(
      id: '',
      product: product,
      size: product.sizes.first,
      sugar: '100%',
      ice: 'Bình thường',
      toppings: const [],
      quantity: 1,
    );

    controller
      ..addItem(baseItem)
      ..addItem(baseItem)
      ..addItem(baseItem.copyWith(note: 'Kem để riêng'));

    expect(controller.cart, hasLength(2));
    expect(controller.cart.first.quantity, 2);
    expect(controller.totalQuantity, 3);
  });

  test('repository chống gửi trùng cùng request id', () async {
    final tables = DemoTableRepository.instance;
    final repository = MockOrderRepository(tables: tables);
    final controller = CreateOrderController();
    addTearDown(controller.dispose);
    final product = controller.filteredProducts.first;
    final item = CartItem(
      id: 'cart_1',
      product: product,
      size: product.sizes.first,
      sugar: '100%',
      ice: 'Bình thường',
      toppings: const [],
      quantity: 1,
    );
    final before = tables.findByCode('B10')!.orders.length;

    final first = await repository.submit(
      tableCode: 'B10',
      guestCount: 2,
      items: [item],
      requestId: 'B10-idempotent-test',
    );
    final second = await repository.submit(
      tableCode: 'B10',
      guestCount: 2,
      items: [item],
      requestId: 'B10-idempotent-test',
    );

    expect(second.orderCode, first.orderCode);
    expect(tables.findByCode('B10')!.orders.length, before + 1);
  });
}
