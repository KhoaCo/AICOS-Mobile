import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/order_creation_models.dart';
import '../../repositories/customer/customer_demo_fixtures.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../widgets/create_order/topping_selector.dart'
    show normalizeVietnamese;
import 'customer_context_controller.dart';

/// Public menu + banners. Browsing never needs a QR and never writes a cart.
class CustomerCatalogController extends ChangeNotifier {
  CustomerCatalogController(this._repository);
  final CustomerRepository _repository;

  LoadStatus status = LoadStatus.idle;
  String? error;
  List<Product> products = const [];
  List<Topping> toppings = const [];
  List<PromoBanner> banners = const [];

  ProductCategory category = ProductCategory.all;
  String query = '';

  Future<void> load() async {
    status = LoadStatus.loading;
    error = null;
    notifyListeners();
    try {
      final data = await _repository.catalog();
      banners = await _repository.banners();
      products = data.products;
      toppings = data.toppings;
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      status = LoadStatus.error;
      error = e.message;
    }
    notifyListeners();
  }

  void setCategory(ProductCategory next) {
    category = next;
    notifyListeners();
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  /// Accent-insensitive search plus category filter.
  List<Product> get filtered {
    final needle = normalizeVietnamese(query.trim());
    return [
      for (final product in products)
        if ((category == ProductCategory.all || product.category == category) &&
            (needle.isEmpty ||
                normalizeVietnamese(product.name).contains(needle) ||
                normalizeVietnamese(product.description).contains(needle)))
          product,
    ];
  }

  List<Product> get featured => [
    for (final id in CustomerDemoFixtures.featuredProductIds)
      ...products.where((p) => p.id == id),
  ];

  Product? productById(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  List<Topping> allowedToppings(Product product) => [
    for (final id in product.allowedToppingIds)
      ...toppings.where((t) => t.id == id),
  ];
}
