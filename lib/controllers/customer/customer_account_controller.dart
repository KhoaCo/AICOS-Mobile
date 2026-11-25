import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_repository.dart';
import 'customer_context_controller.dart';

/// Personal data of the signed-in customer (vouchers, history, suggestions). Cleared on logout; a Guest never has any.
class CustomerAccountController extends ChangeNotifier {
  CustomerAccountController(this._repository, this._context) {
    _context.addListener(_onContextChanged);
  }
  final CustomerRepository _repository;
  final CustomerContextController _context;

  LoadStatus status = LoadStatus.idle;
  String? error;
  List<CustomerVoucher> vouchers = const [];
  List<CustomerPastOrder> history = const [];
  List<String> suggestedProductIds = const [];
  String? _loadedFor;

  void _onContextChanged() {
    final id = _context.identity?.id;
    if (id == _loadedFor) return;
    if (id == null) {
      _loadedFor = null;
      vouchers = const [];
      history = const [];
      suggestedProductIds = const [];
      status = LoadStatus.idle;
      error = null;
      notifyListeners();
    } else {
      load();
    }
  }

  Future<void> load() async {
    final id = _context.identity?.id;
    if (id == null) return;
    _loadedFor = id;
    status = LoadStatus.loading;
    error = null;
    notifyListeners();
    try {
      final nextVouchers = await _repository.vouchers(id);
      final nextHistory = await _repository.history(id);
      final nextSuggestions = await _repository.suggestedProductIds(id);
      if (_context.identity?.id != id) return;
      vouchers = nextVouchers;
      history = nextHistory;
      suggestedProductIds = nextSuggestions;
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      if (_context.identity?.id != id) return;
      status = LoadStatus.error;
      error = e.message;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _context.removeListener(_onContextChanged);
    super.dispose();
  }
}
