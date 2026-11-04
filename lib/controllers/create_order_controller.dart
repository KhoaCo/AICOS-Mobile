import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/order_creation_models.dart';
import '../repositories/mock_product_repository.dart';
import '../repositories/product_catalog_repository.dart';

class CreateOrderController extends ChangeNotifier {
  CreateOrderController({
    ProductCatalogRepository products = const MockProductRepository(),
    bool useDynamicCategories = false,
  }) : _useDynamicCategories = useDynamicCategories,
       _repository = products,
       _products = List.of(products.initialData?.products ?? const <Product>[]),
       _toppings = List.of(products.initialData?.toppings ?? const <Topping>[]);

  final ProductCatalogRepository _repository;
  final bool _useDynamicCategories;
  final List<Product> _products;
  final List<Topping> _toppings;
  final List<CartItem> _cart = [];
  var _category = ProductCategory.all;
  var _query = '';
  var _nextCartId = 1;
  var _isLoading = false;
  bool _disposed = false;
  String? _loadError;
  String? _backendCategoryId;
  String? get backendCategoryId => _backendCategoryId;
  bool get usesBackendCategories =>
      _useDynamicCategories || _products.any((p) => p.backendOptions);
  Map<String, String> get backendCategories => {
    for (final product in _products)
      if (product.categoryId != null)
        product.categoryId!: product.categoryName ?? '',
  };
  void setBackendCategory(String? id) {
    _backendCategoryId = id;
    notifyListeners();
  }

  ProductCategory get category => _category;
  String get query => _query;
  List<CartItem> get cart => List.unmodifiable(_cart);
  List<Topping> get toppings => List.unmodifiable(_toppings);
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;
  bool get hasCatalogProducts => _products.isNotEmpty;
  int get totalQuantity => _cart.fold(0, (sum, item) => sum + item.quantity);
  int get totalPrice => _cart.fold(0, (sum, item) => sum + item.totalPrice);

  List<Product> get filteredProducts {
    final normalizedQuery = _normalize(_query);
    return _products.where((product) {
      final inCategory = usesBackendCategories
          ? (_backendCategoryId == null ||
                product.categoryId == _backendCategoryId)
          : _category == ProductCategory.all || product.category == _category;
      final searchable = _normalize('${product.name} ${product.description}');
      return inCategory &&
          (normalizedQuery.isEmpty || searchable.contains(normalizedQuery));
    }).toList();
  }

  List<Topping> allowedToppings(Product product) => _toppings
      .where((topping) => product.allowedToppingIds.contains(topping.id))
      .toList();

  Future<void> loadCatalog() async {
    if (_disposed) return;
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      final catalog = await _repository.load();
      if (_disposed) return;
      _products
        ..clear()
        ..addAll(catalog.products);
      _toppings
        ..clear()
        ..addAll(catalog.toppings);
    } on SessionExpiredException {
      rethrow;
    } on Object {
      _loadError = 'Không thể tải menu. Vui lòng thử lại.';
    } finally {
      if (!_disposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void setCategory(ProductCategory category) {
    _category = category;
    notifyListeners();
  }

  void setQuery(String query) {
    _query = query;
    notifyListeners();
  }

  void addItem(CartItem item) {
    final matchingIndex = _cart.indexWhere(
      (existing) => existing.configurationKey == item.configurationKey,
    );
    if (matchingIndex >= 0) {
      final existing = _cart[matchingIndex];
      _cart[matchingIndex] = existing.copyWith(
        quantity: existing.quantity + item.quantity,
      );
    } else {
      _cart.add(item.copyWith(id: 'cart_${_nextCartId++}'));
    }
    notifyListeners();
  }

  void updateItem(String id, CartItem updated) {
    final index = _cart.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _cart.removeAt(index);
    addItem(updated.copyWith(id: id));
  }

  void changeQuantity(String id, int delta) {
    final index = _cart.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final next = _cart[index].quantity + delta;
    if (next <= 0) {
      _cart.removeAt(index);
    } else {
      _cart[index] = _cart[index].copyWith(quantity: next);
    }
    notifyListeners();
  }

  void removeItem(String id) {
    _cart.removeWhere((item) => item.id == id);
    notifyListeners();
  }

  void clearCart() {
    _cart.clear();
    notifyListeners();
  }

  void restoreCart(List<CartItem> items) {
    _cart
      ..clear()
      ..addAll(items);
    final restoredIds = items
        .map((item) => int.tryParse(item.id.replaceFirst('cart_', '')) ?? 0)
        .toList();
    final largestId = restoredIds.isEmpty
        ? 0
        : restoredIds.reduce((left, right) => left > right ? left : right);
    _nextCartId = largestId + 1;
    notifyListeners();
  }

  static String _normalize(String value) {
    var normalized = value.toLowerCase();
    const groups = {
      'a': 'àáạảãâầấậẩẫăằắặẳẵ',
      'e': 'èéẹẻẽêềếệểễ',
      'i': 'ìíịỉĩ',
      'o': 'òóọỏõôồốộổỗơờớợởỡ',
      'u': 'ùúụủũưừứựửữ',
      'y': 'ỳýỵỷỹ',
      'd': 'đ',
    };
    for (final entry in groups.entries) {
      for (final character in entry.value.split('')) {
        normalized = normalized.replaceAll(character, entry.key);
      }
    }
    return normalized;
  }
}
