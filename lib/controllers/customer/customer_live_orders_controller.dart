import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_repository.dart';
import 'customer_context_controller.dart';

/// The open orders of the signed-in member that were not placed from this phone's table: at the counter, to take away, or ahead of time.
/// The shop (cashier) can attach a customer to an order, and the Backend lists those orders for that customer, so the status bar can
/// follow them. A guest has no account, so nothing is read for a guest and nothing is guessed.
class CustomerLiveOrdersController extends ChangeNotifier {
  CustomerLiveOrdersController(
    this._repository,
    this._context, {
    this.pollInterval,
  });

  final CustomerRepository _repository;
  final CustomerContextController _context;

  /// How often the list is read again while a member is signed in; null reads only on sign-in, on resume and on demand.
  final Duration? pollInterval;

  List<CustomerLiveOrder> orders = const [];
  Timer? _timer;
  bool _busy = false;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    final id = _context.identity?.id;
    if (id == null) {
      _clear();
      return;
    }
    if (_busy || _disposed) return;
    _busy = true;
    try {
      final next = await _repository.liveOrders(id);
      if (_disposed || _context.identity?.id != id) return;
      orders = next;
      _notify();
    } on CustomerApiException {
      // Keep what is on screen; the next read tries again.
    } finally {
      _busy = false;
    }
  }

  void onSignedIn() {
    unawaited(refresh());
    final every = pollInterval;
    if (every == null) return;
    _timer?.cancel();
    _timer = Timer.periodic(every, (_) => unawaited(refresh()));
  }

  void onSignedOut() {
    _timer?.cancel();
    _timer = null;
    _clear();
  }

  void _clear() {
    if (orders.isEmpty) return;
    orders = const [];
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
