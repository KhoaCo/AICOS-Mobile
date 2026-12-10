import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/order_creation_models.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../widgets/create_order/topping_selector.dart'
    show normalizeVietnamese;
import 'customer_context_controller.dart';

/// One menu filter chip. [key] is the Backend `categoryId` (real menu) or a [ProductCategory] name (Demo fixtures).
class CatalogCategory {
  const CatalogCategory(this.key, this.label);
  final String key, label;
}

/// Public menu + banners of the selected branch. Browsing never needs a QR and never writes a cart. With a real
/// Backend the menu follows the selected branch: a branch change drops the old menu and loads the new one, and a late
/// response for a previous branch is ignored.
class CustomerCatalogController extends ChangeNotifier {
  CustomerCatalogController(this._repository, this._context) {
    _context.addListener(_onContextChanged);
  }
  final CustomerRepository _repository;
  final CustomerContextController _context;

  static const allKey = 'all';

  LoadStatus status = LoadStatus.idle;
  String? error;
  List<Product> products = const [];
  List<Topping> toppings = const [];
  List<PromoBanner> banners = const [];
  List<String> bestSellerIds = const [];

  String selectedCategory = allKey;
  String query = '';

  Future<void>? _inflight;
  String? _inflightBranch, _loadedBranch;

  void _onContextChanged() {
    final id = _context.branch?.id;
    // Demo has one fixture menu; the real menu is per branch.
    if (_repository.isDemo || id == null || id == _loadedBranch) return;
    if (id == _inflightBranch) return;
    products = const [];
    toppings = const [];
    selectedCategory = allKey;
    load();
  }

  Future<void> load() {
    final branchId = _context.branch?.id;
    if (!_repository.isDemo && branchId == null) {
      // Branches are not loaded yet; the context listener starts the load once a branch is chosen.
      return Future.value();
    }
    if (_inflight != null && _inflightBranch == branchId) return _inflight!;
    _inflightBranch = branchId;
    final future = _load(branchId);
    _inflight = future;
    return future;
  }

  Future<void> _load(String? branchId) async {
    status = LoadStatus.loading;
    error = null;
    notifyListeners();
    try {
      final data = await _repository.catalog(branchId: branchId);
      final loadedBanners = await _repository.banners();
      // Best sellers only decorate Home: a failure there must not hide the menu.
      var top = const <String>[];
      try {
        top = await _repository.bestSellers(branchId: branchId);
      } on CustomerApiException {
        top = const [];
      }
      if (_context.branch?.id != branchId && !_repository.isDemo) return;
      bestSellerIds = top;
      products = data.products;
      toppings = data.toppings;
      banners = loadedBanners;
      _loadedBranch = branchId;
      if (selectedCategory != allKey &&
          !categories.any((c) => c.key == selectedCategory)) {
        selectedCategory = allKey;
      }
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      if (_context.branch?.id != branchId && !_repository.isDemo) return;
      status = LoadStatus.error;
      error = e.message;
    } finally {
      if (_inflightBranch == branchId) {
        _inflight = null;
        _inflightBranch = null;
      }
    }
    notifyListeners();
  }

  void selectCategory(String key) {
    selectedCategory = key;
    notifyListeners();
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  bool get _dynamicCategories => products.any((p) => p.categoryId != null);

  /// Chips for the categories that actually have products: Backend categories (in menu order) or the Demo enum.
  List<CatalogCategory> get categories {
    if (_dynamicCategories) {
      final seen = <String>{};
      return [
        for (final p in products)
          if (p.categoryId != null && seen.add(p.categoryId!))
            CatalogCategory(p.categoryId!, p.categoryName ?? 'Khác'),
      ];
    }
    return [
      for (final c in ProductCategory.values)
        if (c != ProductCategory.all && products.any((p) => p.category == c))
          CatalogCategory(c.name, c.label),
    ];
  }

  bool _inSelected(Product p) =>
      selectedCategory == allKey ||
      (_dynamicCategories
          ? p.categoryId == selectedCategory
          : p.category.name == selectedCategory);

  /// Accent-insensitive search plus category filter.
  List<Product> get filtered {
    final needle = normalizeVietnamese(query.trim());
    return [
      for (final product in products)
        if (_inSelected(product) &&
            (needle.isEmpty ||
                normalizeVietnamese(product.name).contains(needle) ||
                normalizeVietnamese(product.description).contains(needle)))
          product,
    ];
  }

  /// "Món nổi bật" on Home: what the branch sells most. A branch with no sales yet shows the first dishes of its menu.
  List<Product> get featured {
    final top = [
      for (final id in bestSellerIds) ...products.where((p) => p.id == id),
    ];
    return top.isNotEmpty ? top : products.take(6).toList();
  }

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

  @override
  void dispose() {
    _context.removeListener(_onContextChanged);
    super.dispose();
  }
}
