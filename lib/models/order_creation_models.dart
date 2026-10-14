enum ProductCategory { all, coffee, tea, freeze, juice, other }

extension ProductCategoryLabel on ProductCategory {
  String get label => switch (this) {
    ProductCategory.all => 'Tất cả',
    ProductCategory.coffee => 'Cà phê',
    ProductCategory.tea => 'Trà trái cây',
    ProductCategory.freeze => 'Freeze / Đá xay',
    ProductCategory.juice => 'Nước ép & Trái cây',
    ProductCategory.other => 'Bánh & Khác',
  };
}

class ProductSize {
  const ProductSize({required this.name, required this.extraPrice});
  final String name;
  final int extraPrice;
}

class Topping {
  const Topping({required this.id, required this.name, required this.price});
  final String id;
  final String name;
  final int price;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.icon,
    required this.available,
    required this.sizes,
    required this.allowedToppingIds,
    this.suggestedToppingIds = const [],
    this.supportsSugar = true,
    this.supportsIce = true,
  });

  final String id;
  final String name;
  final ProductCategory category;
  final int price;
  final String description;
  final String icon;
  final bool available;
  final List<ProductSize> sizes;
  final List<String> allowedToppingIds;
  final List<String> suggestedToppingIds;
  final bool supportsSugar;
  final bool supportsIce;
}

class CartTopping {
  const CartTopping({required this.topping, required this.quantity});
  final Topping topping;
  final int quantity;

  int get totalPrice => topping.price * quantity;
  CartTopping copyWith({int? quantity}) =>
      CartTopping(topping: topping, quantity: quantity ?? this.quantity);
}

class CartItem {
  const CartItem({
    required this.id,
    required this.product,
    required this.size,
    required this.quantity,
    required this.toppings,
    this.sugar,
    this.ice,
    this.note = '',
  });

  final String id;
  final Product product;
  final ProductSize size;
  final String? sugar;
  final String? ice;
  final List<CartTopping> toppings;
  final String note;
  final int quantity;

  int get unitPrice =>
      product.price +
      size.extraPrice +
      toppings.fold<int>(0, (sum, item) => sum + item.totalPrice);
  int get totalPrice => unitPrice * quantity;

  String get configurationKey {
    final toppingKey = [...toppings]
      ..sort((a, b) => a.topping.id.compareTo(b.topping.id));
    return [
      product.id,
      size.name,
      sugar ?? '',
      ice ?? '',
      for (final item in toppingKey) '${item.topping.id}:${item.quantity}',
      note.trim(),
    ].join('|');
  }

  CartItem copyWith({
    String? id,
    Product? product,
    ProductSize? size,
    String? sugar,
    String? ice,
    List<CartTopping>? toppings,
    String? note,
    int? quantity,
  }) {
    return CartItem(
      id: id ?? this.id,
      product: product ?? this.product,
      size: size ?? this.size,
      sugar: sugar ?? this.sugar,
      ice: ice ?? this.ice,
      toppings: toppings ?? this.toppings,
      note: note ?? this.note,
      quantity: quantity ?? this.quantity,
    );
  }
}

class OrderSubmissionResult {
  const OrderSubmissionResult({
    required this.orderCode,
    required this.tableCode,
  });
  final String orderCode;
  final String tableCode;
}
