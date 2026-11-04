import '../models/main_operations.dart';
import '../models/order_creation_models.dart';
import 'main_identity_repository.dart';
import 'product_catalog_repository.dart';

class MainProductCatalogRepository implements ProductCatalogRepository {
  MainProductCatalogRepository(this.identity, this.branchId);
  final MainIdentityRepository identity;
  final String branchId;
  @override
  ProductCatalogData? get initialData => null;

  @override
  Future<ProductCatalogData> load() async {
    final json = jsonObject(
      await identity.request('GET', '/api/v1/menu/branches/$branchId/menu'),
    );
    if (json['branchId'] != branchId) {
      throw const FormatException('Chi nhánh không khớp.');
    }
    final products = <Product>[];
    for (final category in jsonObjects(json['categories'])) {
      for (final product in jsonObjects(category['products'])) {
        products.add(
          Product(
            id: product['id'] as String,
            name: product['name'] as String,
            category: ProductCategory.other,
            categoryId: category['id'] as String,
            categoryName: category['name'] as String,
            price: money(product['price']),
            description: product['description'] as String? ?? '',
            imageUrl: product['imageUrl'] as String?,
            icon: _productIcon(product['tags']),
            available: product['isAvailable'] as bool,
            sizes: const [ProductSize(name: 'Theo thực đơn', extraPrice: 0)],
            allowedToppingIds: const [],
            supportsSugar: false,
            supportsIce: false,
            backendOptions: true,
            optionGroups: jsonObjects(product['optionGroups']).map((group) {
              final options = jsonObjects(group['options'])
                  .map(
                    (option) => Topping(
                      id: option['id'] as String,
                      name: option['name'] as String,
                      price: money(option['priceDelta']),
                      maxQuantity: 1,
                      isDefault: option['isDefault'] as bool,
                      requiresOptionId: option['requiresOptionId'] as String?,
                    ),
                  )
                  .toList();
              final single = group['selectionType'] == 'Single';
              return ProductOptionGroup(
                id: group['id'] as String,
                name: group['name'] as String,
                kind: switch (group['kind']) {
                  'Size' => ProductOptionGroupKind.size,
                  'Sugar' => ProductOptionGroupKind.sugar,
                  'Ice' => ProductOptionGroupKind.ice,
                  'Topping' => ProductOptionGroupKind.topping,
                  _ => ProductOptionGroupKind.other,
                },
                minSelect: group['isRequired'] == true ? 1 : 0,
                maxSelect: single
                    ? 1
                    : group['maxSelections'] as int? ?? options.length,
                singleChoice: single,
                options: options,
              );
            }).toList(),
          ),
        );
      }
    }
    return ProductCatalogData(products: products, toppings: const []);
  }

  static String _productIcon(Object? tags) {
    if (tags is! List) return '☕';
    if (tags.contains('combo')) return '🍱';
    if (tags.contains('food')) return '🥪';
    return '☕';
  }
}
