import '../models/order_creation_models.dart';

class ProductCatalogData {
  const ProductCatalogData({required this.products, required this.toppings});

  const ProductCatalogData.empty() : products = const [], toppings = const [];

  final List<Product> products;
  final List<Topping> toppings;
}

abstract interface class ProductCatalogRepository {
  ProductCatalogData? get initialData;

  Future<ProductCatalogData> load();
}
