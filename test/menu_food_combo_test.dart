import 'dart:convert';

import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/controllers/main_option_selection.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_product_catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart'
    show jsonResponse, diningTable, mainOrder, counterCapabilities;
import 'main_identity_repository_test.dart' show repository, authResponse;

Map<String, dynamic> catalog() => {
  'branchId': 'branch-id',
  'categories': [
    {
      'id': 'food',
      'name': 'Đồ ăn',
      'products': [
        {
          'id': 'hotdog',
          'name': 'Bánh mì hotdog',
          'description': 'Bánh mì kẹp xúc xích',
          'price': 29000,
          'tags': ['food'],
          'isAvailable': true,
          'optionGroups': [],
        },
      ],
    },
    {
      'id': 'combo',
      'name': 'Combo',
      'products': [
        {
          'id': 'combo-1',
          'name': 'Combo Bạc xỉu + Bánh mì hotdog',
          'description': 'Một bạc xỉu M và một hotdog',
          'price': 55000,
          'tags': ['combo'],
          'isAvailable': true,
          'optionGroups': [
            for (final group in ['sugar', 'ice'])
              {
                'id': group,
                'name': group == 'sugar' ? 'Đường' : 'Đá',
                'isRequired': true,
                'selectionType': 'Single',
                'maxSelections': null,
                'options': [
                  {
                    'id': '$group-default',
                    'name': 'Bình thường',
                    'priceDelta': 0,
                    'isDefault': true,
                    'requiresOptionId': null,
                  },
                ],
              },
          ],
        },
      ],
    },
  ],
};

void main() {
  test(
    'food and fixed-price combo load from API with dynamic categories and defaults',
    () async {
      final identity = repository(
        MockClient(
          (request) async => request.url.path.endsWith('/login')
              ? authResponse()
              : jsonResponse(catalog()),
        ),
      );
      await identity.login('cashier', 'secret');
      final products = MainProductCatalogRepository(identity, 'branch-id');
      final data = await products.load();
      expect(data.products.first.icon, '🥪');
      final combo = data.products.last;
      expect(combo.icon, '🍱');
      expect(combo.categoryName, 'Combo');
      final selection = MainOptionSelection(combo);
      expect(selection.error, isNull);
      final item = CartItem(
        id: '',
        product: combo,
        size: combo.sizes.first,
        quantity: 1,
        toppings: const [],
        backendOptionIds: selection.selected.toList(),
      );
      expect(item.unitPrice, 55000);
      final controller = CreateOrderController(
        products: products,
        useDynamicCategories: true,
      );
      addTearDown(controller.dispose);
      await controller.loadCatalog();
      controller.setQuery('hotdog');
      expect(controller.filteredProducts, hasLength(2));
      controller.setBackendCategory('combo');
      expect(controller.filteredProducts.single.id, 'combo-1');
    },
  );

  test(
    'API cart sends twelve guests on two-seat table as note and uses combo IDs/options',
    () async {
      var posts = 0;
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.endsWith('/menu')) {
            return jsonResponse(catalog());
          }
          if (request.url.path.endsWith('/capabilities')) {
            return jsonResponse(counterCapabilities);
          }
          posts++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['note'], 'Số khách thông báo: 12');
          expect(body['tableId'], 'table-1');
          final line = (body['items'] as List).single as Map<String, dynamic>;
          expect(line['productId'], 'combo-1');
          expect(
            line['optionIds'],
            containsAll(['sugar-default', 'ice-default']),
          );
          expect(line.containsKey('price'), isFalse);
          return jsonResponse(mainOrder(), 201);
        }),
      );
      await identity.login('cashier', 'secret');
      final combo = (await MainProductCatalogRepository(
        identity,
        'branch-id',
      ).load()).products.last;
      final item = CartItem(
        id: 'cart-1',
        product: combo,
        size: combo.sizes.first,
        quantity: 1,
        toppings: const [],
        backendOptionIds: MainOptionSelection(combo).selected.toList(),
      );
      await MainOperationsRepository(identity).submitCart(
        branchId: 'branch-id',
        requestId: 'guest-count-test',
        items: [item],
        guestCount: 12,
        customerName: '',
        table: MainDiningTable.fromJson({...diningTable(), 'capacity': 2}),
      );
      expect(posts, 1);
    },
  );
}
