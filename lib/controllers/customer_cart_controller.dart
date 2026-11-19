import 'package:flutter/foundation.dart';

import '../models/order_creation_models.dart';

/// The customer's cart: lines with their options, an optional voucher and its discount. One cart per screen (table or takeaway).
class CustomerCartController extends ChangeNotifier {
  final List<CartItem> _items = [];
  String? _voucherCode;
  int _discount = 0;
  var _seq = 0;

  List<CartItem> get items => List.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;
  int get count => _items.fold(0, (sum, item) => sum + item.quantity);
  int get subtotal => _items.fold(0, (sum, item) => sum + item.totalPrice);
  String? get voucherCode => _voucherCode;
  int get discount => _discount > subtotal ? subtotal : _discount;
  int get total => subtotal - discount;

  /// Same drink with the same options adds to the existing line.
  void add(CartItem item) {
    final i = _items.indexWhere(
      (line) => line.configurationKey == item.configurationKey,
    );
    if (i >= 0) {
      _items[i] = _items[i].copyWith(
        quantity: _items[i].quantity + item.quantity,
      );
    } else {
      _items.add(item.copyWith(id: 'line-${++_seq}'));
    }
    _dropVoucher();
    notifyListeners();
  }

  void replace(String id, CartItem item) {
    final i = _items.indexWhere((line) => line.id == id);
    if (i < 0) return;
    _items[i] = item.copyWith(id: id);
    _dropVoucher();
    notifyListeners();
  }

  void setQuantity(String id, int quantity) {
    final i = _items.indexWhere((line) => line.id == id);
    if (i < 0) return;
    if (quantity <= 0) {
      _items.removeAt(i);
    } else {
      _items[i] = _items[i].copyWith(quantity: quantity);
    }
    _dropVoucher();
    notifyListeners();
  }

  void applyVoucher(String code, int discount) {
    _voucherCode = code.trim().toUpperCase();
    _discount = discount;
    notifyListeners();
  }

  void removeVoucher() {
    _dropVoucher();
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _dropVoucher();
    notifyListeners();
  }

  /// The discount depends on the amount: changing the cart asks the customer to apply the code again.
  void _dropVoucher() {
    _voucherCode = null;
    _discount = 0;
  }
}
