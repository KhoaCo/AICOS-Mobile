import 'dart:async';

import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/mock_product_repository.dart';
import 'package:aicos_mobile/repositories/product_catalog_repository.dart';
import 'package:aicos_mobile/widgets/create_order/cart_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CartItem line(Product product, {int quantity = 1, String note = ''}) =>
    CartItem(
      id: 'restored',
      product: product,
      size: product.sizes.first,
      quantity: quantity,
      toppings: const [],
      note: note,
    );

class ChangingCatalog implements ProductCatalogRepository {
  ProductCatalogData data = const MockProductRepository().initialData;
  Completer<ProductCatalogData>? pending;
  int calls = 0;
  @override
  ProductCatalogData? get initialData => data;
  @override
  Future<ProductCatalogData> load() async {
    calls++;
    return pending == null ? data : pending!.future;
  }
}

void main() {
  late CreateOrderController controller;
  late Product product;
  setUp(() {
    controller = CreateOrderController(useDynamicCategories: true);
    product = controller.filteredProducts.first;
  });
  tearDown(() => controller.dispose());

  test('duplicate configuration cannot silently exceed 99', () {
    expect(controller.addItem(line(product, quantity: 99)), isTrue);
    final id = controller.cart.single.id;
    expect(controller.addItem(line(product)), isFalse);
    expect(controller.cart.single.id, id);
    expect(controller.totalQuantity, 99);
    expect(controller.cartError, contains('99'));
  });

  test('failed edit merge preserves both original lines atomically', () {
    controller.addItem(line(product, quantity: 98));
    controller.addItem(line(product, quantity: 2, note: 'ít sữa'));
    final before = controller.cart;
    final edited = before.last;
    expect(
      controller.updateItem(edited.id, edited.copyWith(note: '')),
      isFalse,
    );
    expect(controller.cart, orderedEquals(before));
    expect(
      controller.updateItem(edited.id, edited.copyWith(quantity: 1, note: '')),
      isTrue,
    );
    expect(controller.cart.single.id, before.first.id);
    expect(controller.cart.single.quantity, 99);
  });

  test('line 51 refused but merge at 50 lines succeeds', () {
    for (var i = 0; i < 50; i++) {
      expect(controller.addItem(line(product, note: '$i')), isTrue);
    }
    expect(controller.addItem(line(product, note: '51')), isFalse);
    expect(controller.cart.length, 50);
    expect(controller.addItem(line(product, note: '0')), isTrue);
    expect(controller.cart.first.quantity, 2);
    expect(controller.cartError, isNull);
  });

  test('restored invalid cart can be inspected and repaired', () {
    controller.restoreCart([line(product, quantity: 100)]);
    expect(controller.cartValidationError, isNotNull);
    controller.changeQuantity('restored', -1);
    expect(controller.cart.single.quantity, 99);
    expect(controller.cartValidationError, isNull);
    controller.changeQuantity('restored', 1);
    expect(controller.cart.single.quantity, 99);
    controller.removeItem('restored');
    expect(controller.cartError, isNull);
  });

  test(
    'overlapping refreshes share one catalog read and reset removed filter',
    () async {
      final catalog = ChangingCatalog();
      final custom = CreateOrderController(
        products: catalog,
        useDynamicCategories: true,
      );
      addTearDown(custom.dispose);
      custom.setBackendCategory('removed-category');
      catalog.pending = Completer<ProductCatalogData>();
      final first = custom.loadCatalog();
      await custom.loadCatalog();
      expect(catalog.calls, 1);
      catalog.pending!.complete(catalog.data);
      await first;
      expect(custom.backendCategoryId, isNull);
      expect(custom.filteredProducts, isNotEmpty);
    },
  );

  testWidgets('cart disables increment at 99 and submit for invalid draft', (
    tester,
  ) async {
    controller.addItem(line(product, quantity: 99));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartBottomSheet(
            table: null,
            isTakeaway: true,
            controller: controller,
            onEdit: (_) {},
            onConfirm: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is IconButton &&
                  widget.tooltip == 'Tăng số lượng trong giỏ',
            ),
          )
          .onPressed,
      isNull,
    );
    controller.restoreCart([line(product, quantity: 100)]);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Xác nhận đơn'),
          )
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
