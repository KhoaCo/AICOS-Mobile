import '../models/main_operations.dart';
import '../models/order_creation_models.dart';
import 'product_catalog_repository.dart';

/// Pure parser of a branch menu (`BranchMenuResponse`): the authenticated Staff menu and the public Guest menu share
/// this JSON shape, so both reuse it. It performs no I/O and holds no credentials.
ProductCatalogData parseBranchMenu(
  Map<String, dynamic> json,
  String expectedBranchId,
) {
  if (json['branchId'] != expectedBranchId) {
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

String _productIcon(Object? tags) {
  if (tags is! List) return '☕';
  if (tags.contains('combo')) return '🍱';
  if (tags.contains('food')) return '🥪';
  return '☕';
}
