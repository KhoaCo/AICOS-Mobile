import 'package:flutter/foundation.dart';

import '../models/order_creation_models.dart';
import '../repositories/mock_product_repository.dart';

class CreateOrderController extends ChangeNotifier {
  CreateOrderController({
    MockProductRepository products = const MockProductRepository(),
  }) : _repository = products,
       _products = products.products;

  final MockProductRepository _repository;
  final List<Product> _products;
  final List<CartItem> _cart = [];
  var _category = ProductCategory.all;
  var _query = '';
  var _nextCartId = 1;

  ProductCategory get category => _category;
  String get query => _query;
  List<CartItem> get cart => List.unmodifiable(_cart);
  List<Topping> get toppings => _repository.toppings;
  int get totalQuantity => _cart.fold(0, (sum, item) => sum + item.quantity);
  int get totalPrice => _cart.fold(0, (sum, item) => sum + item.totalPrice);

  List<Product> get filteredProducts {
    final normalizedQuery = _normalize(_query);
    return _products.where((product) {
      final inCategory =
          _category == ProductCategory.all || product.category == _category;
      final searchable = _normalize('${product.name} ${product.description}');
      return inCategory &&
          (normalizedQuery.isEmpty || searchable.contains(normalizedQuery));
    }).toList();
  }

  List<Topping> allowedToppings(Product product) => _repository.toppings
      .where((topping) => product.allowedToppingIds.contains(topping.id))
      .toList();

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
