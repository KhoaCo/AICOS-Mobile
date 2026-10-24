import 'dart:convert';

import '../models/order_creation_models.dart';
import '../services/authenticated_api_client.dart';
import 'product_catalog_repository.dart';

class ApiProductCatalogRepository implements ProductCatalogRepository {
  const ApiProductCatalogRepository({required AuthenticatedApiClient client})
    : _client = client;

  final AuthenticatedApiClient _client;

  @override
  ProductCatalogData? get initialData => null;

  @override
  Future<ProductCatalogData> load() async {
    final response = await _client.get('/api/v1/menu/catalog');
    if (response.statusCode != 200) {
      throw ApiRequestException(
        statusCode: response.statusCode,
        message: _problemMessage(response.body),
      );
    }
    try {
      return _parse(response.body);
    } on FormatException {
      throw const ApiRequestException(
        message: 'Dữ liệu menu từ Backend không hợp lệ.',
      );
    }
  }

  static ProductCatalogData _parse(String body) {
    final payload = jsonDecode(body);
    if (payload is! Map<String, dynamic> || payload['categories'] is! List) {
      throw const FormatException('Catalog categories are missing.');
    }

    final products = <Product>[];
    final toppingsById = <String, Topping>{};
    for (final categoryValue in payload['categories'] as List) {
      if (categoryValue is! Map<String, dynamic>) {
        throw const FormatException('Invalid catalog category.');
      }
      final categoryName = categoryValue['name'] as String?;
      final productValues = categoryValue['products'];
      if (categoryName == null || productValues is! List) {
        throw const FormatException('Invalid catalog category fields.');
      }

      for (final productValue in productValues) {
        if (productValue is! Map<String, dynamic>) {
          throw const FormatException('Invalid catalog product.');
        }
        products.add(_parseProduct(productValue, categoryName, toppingsById));
      }
    }
    return ProductCatalogData(
      products: products,
      toppings: toppingsById.values.toList(growable: false),
    );
  }

  static Product _parseProduct(
    Map<String, dynamic> value,
    String categoryName,
    Map<String, Topping> toppingsById,
  ) {
    final id = value['id'] as String?;
    final name = value['name'] as String?;
    final variantsValue = value['variants'];
    final groupsValue = value['optionGroups'];
    if (id == null ||
        name == null ||
        variantsValue is! List ||
        groupsValue is! List) {
      throw const FormatException('Invalid catalog product fields.');
    }

    final variants = variantsValue.map(_parseVariant).toList()
      ..sort((left, right) => left.price.compareTo(right.price));
    final basePrice = variants.isEmpty ? 0 : variants.first.price;
    final sizes = [
      for (final variant in variants)
        ProductSize(
          id: variant.id,
          name: variant.name,
          extraPrice: variant.price - basePrice,
        ),
    ];

    final groups = <ProductOptionGroup>[];
    final allowedToppingIds = <String>[];
    var supportsSugar = false;
    var supportsIce = false;
    for (final groupValue in groupsValue) {
      if (groupValue is! Map<String, dynamic>) {
        throw const FormatException('Invalid option group.');
      }
      final group = _parseOptionGroup(groupValue);
      groups.add(group);
      final normalizedName = group.name.toLowerCase();
      supportsSugar =
          supportsSugar ||
          normalizedName.contains('đường') ||
          normalizedName.contains('sugar');
      supportsIce =
          supportsIce ||
          normalizedName.contains('đá') ||
          normalizedName.contains('ice');
      if (_isToppingGroup(normalizedName)) {
        for (final option in group.options) {
          toppingsById[option.id] = option;
          allowedToppingIds.add(option.id);
        }
      }
    }

    final category = _categoryFor(categoryName);
    return Product(
      id: id,
      name: name,
      category: category,
      categoryName: categoryName,
      price: basePrice,
      description: value['description'] as String? ?? '',
      imageUrl: value['imageUrl'] as String?,
      icon: _iconFor(category),
      available:
          variants.isNotEmpty &&
          !groups.any(
            (group) =>
                group.kind == ProductOptionGroupKind.other &&
                group.minSelect > 0,
          ),
      sizes: sizes,
      allowedToppingIds: allowedToppingIds,
      supportsSugar: supportsSugar,
      supportsIce: supportsIce,
      optionGroups: groups,
    );
  }

  static _CatalogVariant _parseVariant(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid product variant.');
    }
    final id = value['id'] as String?;
    final name = value['sizeName'] as String?;
    final price = value['price'];
    if (id == null || name == null || price is! num) {
      throw const FormatException('Invalid product variant fields.');
    }
    return _CatalogVariant(id: id, name: name, price: price.round());
  }

  static ProductOptionGroup _parseOptionGroup(Map<String, dynamic> value) {
    final id = value['id'] as String?;
    final name = value['name'] as String?;
    final minSelect = value['minSelect'];
    final maxSelect = value['maxSelect'];
    final optionValues = value['options'];
    if (id == null ||
        name == null ||
        minSelect is! int ||
        maxSelect is! int ||
        optionValues is! List) {
      throw const FormatException('Invalid option group fields.');
    }
    final options = optionValues
        .map((optionValue) {
          if (optionValue is! Map<String, dynamic>) {
            throw const FormatException('Invalid product option.');
          }
          final optionId = optionValue['id'] as String?;
          final optionName = optionValue['name'] as String?;
          final price = optionValue['extraPrice'];
          if (optionId == null || optionName == null || price is! num) {
            throw const FormatException('Invalid product option fields.');
          }
          return Topping(
            id: optionId,
            name: optionName,
            price: price.round(),
            maxQuantity: 1,
          );
        })
        .toList(growable: false);
    return ProductOptionGroup(
      id: id,
      name: name,
      minSelect: minSelect,
      maxSelect: maxSelect,
      options: options,
      kind: _groupKind(name),
    );
  }

  static ProductOptionGroupKind _groupKind(String name) {
    final normalized = name.toLowerCase();
    if (normalized.contains('đường') || normalized.contains('sugar')) {
      return ProductOptionGroupKind.sugar;
    }
    if (normalized.contains('đá') || normalized.contains('ice')) {
      return ProductOptionGroupKind.ice;
    }
    if (_isToppingGroup(normalized)) return ProductOptionGroupKind.topping;
    return ProductOptionGroupKind.other;
  }

  static bool _isToppingGroup(String name) =>
      name.contains('topping') ||
      name.contains('thêm') ||
      name.contains('add-on') ||
      name.contains('addon');

  static ProductCategory _categoryFor(String name) {
    final normalized = name.toLowerCase();
    if (normalized.contains('cà phê') || normalized.contains('coffee')) {
      return ProductCategory.coffee;
    }
    if (normalized.contains('trà') || normalized.contains('tea')) {
      return ProductCategory.tea;
    }
    if (normalized.contains('freeze') || normalized.contains('đá xay')) {
      return ProductCategory.freeze;
    }
    if (normalized.contains('ép') ||
        normalized.contains('juice') ||
        normalized.contains('trái cây')) {
      return ProductCategory.juice;
    }
    return ProductCategory.other;
  }

  static String _iconFor(ProductCategory category) => switch (category) {
    ProductCategory.coffee => '☕',
    ProductCategory.tea => '🫖',
    ProductCategory.freeze => '🍵',
    ProductCategory.juice => '🍹',
    ProductCategory.all || ProductCategory.other => '🥐',
  };

  static String _problemMessage(String body) {
    try {
      final payload = jsonDecode(body);
      if (payload is Map<String, dynamic>) {
        return payload['detail'] as String? ??
            payload['title'] as String? ??
            'Không thể tải menu.';
      }
    } on FormatException {
      // Use the localized fallback for non-JSON gateway responses.
    }
    return 'Không thể tải menu.';
  }
}

class _CatalogVariant {
  const _CatalogVariant({
    required this.id,
    required this.name,
    required this.price,
  });

  final String id;
  final String name;
  final int price;
}
