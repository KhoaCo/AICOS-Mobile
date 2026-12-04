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
  var _disposed = false;

  /// Vouchers and history belong to the member at one brand: switching brand reads them again.
  String? get _key {
    final id = _context.identity?.id;
    return id == null ? null : '$id@${_context.brand?.code ?? ''}';
  }

  void _onContextChanged() {
    final id = _key;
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

  /// Reads vouchers and history. [silent] keeps the lists on screen while reading (opening a screen, pull-to-refresh, after an order) instead
  /// of replacing them with a spinner; a failed silent read keeps the old lists and only reports the error when there was nothing to show.
  Future<void> load({bool silent = false}) async {
    final id = _context.identity?.id;
    final key = _key;
    if (id == null || key == null) return;
    final hadData = status == LoadStatus.ready && _loadedFor == key;
    _loadedFor = key;
    if (!(silent && hadData)) {
      status = LoadStatus.loading;
      error = null;
      notifyListeners();
    }
    try {
      final nextVouchers = await _repository.vouchers(id);
      final nextHistory = await _repository.history(id);
      final nextSuggestions = await _repository.suggestedProductIds(id);
      if (_disposed || _key != key) return;
      vouchers = nextVouchers;
      history = nextHistory;
      suggestedProductIds = nextSuggestions;
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      if (_disposed || _key != key) return;
      if (silent && hadData) return; // keep the lists the member already sees
      status = LoadStatus.error;
      error = e.message;
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _context.removeListener(_onContextChanged);
    super.dispose();
  }
}
