import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/order_creation_models.dart';
import '../../repositories/customer/customer_repository.dart';
import 'customer_context_controller.dart';

enum SubmitState { idle, submitting, unknown, failed }

enum PaymentUiState { idle, requesting, unknown, failed }

enum AddResult { added, notScanned, locked }

/// Cart + orders + the session bill for the table session of [CustomerContextController].
/// Cart and orders are scoped to one session id; submit and payment keys are reused for the same payload (idempotent retry).
class CustomerOrderController extends ChangeNotifier {
  CustomerOrderController(
    this._repository,
    this._context, {
    String Function()? newKey,
  }) : _newKey = newKey ?? _defaultKey {
    _context.hasActivity = () => hasActivity;
    _context.addListener(_onContextChanged);
  }

  final CustomerRepository _repository;
  final CustomerContextController _context;
  final String Function() _newKey;
  static var _keySeq = 0;
  static String _defaultKey() =>
      'op-${DateTime.now().microsecondsSinceEpoch}-${++_keySeq}';

  final List<CartItem> _cart = [];
  var _lineSeq = 0;
  CartItem? pendingSelection;

  /// "Ghi chú cho đơn hàng": one note for the whole order, sent with the cart.
  String orderNote = '';
  String? _boundSessionId;

  final Map<String, GuestOrder> _orders = {};
  PaymentAttempt? _attempt;
  bool _paid = false;
  DateTime? _paidAt;
  final _seenEvents = <String>{};

  SubmitState submitState = SubmitState.idle;
  String? submitError;
  GuestOrder? lastSubmitted;
  String? _submitKey, _submitSignature;
  var _submitting = false;

  PaymentUiState paymentState = PaymentUiState.idle;
  String? paymentError;
  String? _payKey;
  PaymentMethod? _payMethod;
  var _paying = false;

  LoadStatus ordersStatus = LoadStatus.idle;
  String? ordersError;

  List<CartItem> get cart => List.unmodifiable(_cart);
  int get cartCount => _cart.fold(0, (sum, item) => sum + item.quantity);
  int get cartTotal => _cart.fold(0, (sum, item) => sum + item.totalPrice);

  List<GuestOrder> get orders =>
      (_orders.values.toList()..sort((a, b) => b.round.compareTo(a.round)));

  SessionBill? get bill {
    final id = _boundSessionId;
    if (id == null) return null;
    return SessionBill(
      sessionId: id,
      orders: _orders.values.toList()
        ..sort((a, b) => a.round.compareTo(b.round)),
      attempt: _attempt,
      paid: _paid,
      paidAt: _paidAt,
    );
  }

  bool get hasActivity =>
      _cart.isNotEmpty ||
      _orders.isNotEmpty ||
      _attempt != null ||
      submitState == SubmitState.unknown ||
      _submitting;

  /// The cart is frozen while a previous submit has an unknown outcome, so a changed payload can never get a new key.
  bool get cartEditable =>
      submitState != SubmitState.unknown &&
      submitState != SubmitState.submitting;

  /// Another order may be added only for a valid, open, unlocked session and an unpaid bill.
  bool get canOrderMore =>
      _context.canOrder && !_paid && !(_attempt?.isPending ?? false);

  void _onContextChanged() {
    final id = _context.session?.id;
    if (id == _boundSessionId) return;
    _boundSessionId = id;
    _cart.clear();
    _orders.clear();
    _attempt = null;
    _paid = false;
    _paidAt = null;
    _resetSubmit();
    _resetPayment();
    notifyListeners();
    if (id != null) refresh();
  }

  void _resetSubmit() {
    submitState = SubmitState.idle;
    submitError = null;
    _submitKey = null;
    _submitSignature = null;
  }

  void _resetPayment() {
    paymentState = PaymentUiState.idle;
    paymentError = null;
    _payKey = null;
    _payMethod = null;
  }

  // ---- Cart ----------------------------------------------------------------------------------------------------

  /// Before a valid scan the choice is only remembered as [pendingSelection]; the cart is never written.
  void rememberSelection(CartItem? item) {
    pendingSelection = item;
    notifyListeners();
  }

  AddResult addToCart(CartItem item) {
    if (_context.session == null) return AddResult.notScanned;
    if (!canOrderMore || !cartEditable) return AddResult.locked;
    final key = item.configurationKey;
    final index = _cart.indexWhere((e) => e.configurationKey == key);
    if (index >= 0) {
      _cart[index] = _cart[index].copyWith(
        quantity: (_cart[index].quantity + item.quantity).clamp(1, 99),
      );
    } else {
      _cart.add(item.copyWith(id: 'line-${++_lineSeq}'));
    }
    pendingSelection = null;
    _resetSubmit();
    notifyListeners();
    return AddResult.added;
  }

  bool updateItem(String id, CartItem replacement) {
    if (!cartEditable || !canOrderMore) return false;
    final index = _cart.indexWhere((e) => e.id == id);
    if (index < 0) return false;
    final merged = _cart.indexWhere(
      (e) => e.id != id && e.configurationKey == replacement.configurationKey,
    );
    if (merged >= 0) {
      _cart[merged] = _cart[merged].copyWith(
        quantity: (_cart[merged].quantity + replacement.quantity).clamp(1, 99),
      );
      _cart.removeAt(index);
    } else {
      _cart[index] = replacement.copyWith(id: id);
    }
    _resetSubmit();
    notifyListeners();
    return true;
  }

  bool changeQuantity(String id, int quantity) {
    if (!cartEditable) return false;
    final index = _cart.indexWhere((e) => e.id == id);
    if (index < 0) return false;
    if (quantity <= 0) {
      _cart.removeAt(index);
    } else {
      _cart[index] = _cart[index].copyWith(quantity: quantity.clamp(1, 99));
    }
    _resetSubmit();
    notifyListeners();
    return true;
  }

  void removeItem(String id) => changeQuantity(id, 0);

  // ---- Submit (idempotent) -------------------------------------------------------------------------------------

  void setOrderNote(String value) {
    if (value == orderNote) return;
    orderNote = value;
    // A different payload must not reuse an old operation key.
    if (submitState != SubmitState.unknown) _resetSubmit();
    notifyListeners();
  }

  String get _cartSignature => [
    for (final item in _cart)
      '${item.configurationKey}x${item.quantity}@${item.unitPrice}',
    '#${orderNote.trim()}',
  ].join(';');

  /// Sends the cart once. A repeat tap, retry or lost ACK reuses the same operation key; an UNKNOWN result is
  /// recovered from the server before anything new is sent.
  Future<GuestOrder?> submit() async {
    if (_submitting || _cart.isEmpty) return null;
    final session = _context.session;
    if (session == null || !canOrderMore) {
      submitState = SubmitState.failed;
      submitError =
          'Phiên bàn hiện không nhận món. Hãy quét lại QR hoặc nhờ nhân viên hỗ trợ.';
      notifyListeners();
      return null;
    }
    _submitting = true;
    final signature = _cartSignature;
    if (_submitKey == null || _submitSignature != signature) {
      _submitKey = _newKey();
      _submitSignature = signature;
    }
    final key = _submitKey!;
    final recover = submitState == SubmitState.unknown;
    submitState = SubmitState.submitting;
    submitError = null;
    notifyListeners();
    try {
      if (recover) {
        final found = await _repository.findOrderByKey(session.id, key);
        if (found != null) return _accept(found);
      }
      final order = await _repository.submitOrder(
        session: session,
        operationKey: key,
        lines: [for (final item in _cart) GuestOrderLine.fromCart(item)],
        note: orderNote.trim(),
      );
      return _accept(order);
    } on CustomerApiException catch (e) {
      submitState = e.outcomeUnknown ? SubmitState.unknown : SubmitState.failed;
      submitError = e.outcomeUnknown
          ? '${e.message} Bấm "Kiểm tra và gửi lại" để xác minh trước khi gửi.'
          : e.message;
      return null;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  GuestOrder _accept(GuestOrder order) {
    _mergeOrder(order);
    _cart.clear();
    orderNote = '';
    lastSubmitted = order;
    _resetSubmit();
    return order;
  }

  void _mergeOrder(GuestOrder order) {
    if (order.sessionId != _boundSessionId) return;
    final existing = _orders[order.id];
    if (existing == null || order.status.rank >= existing.status.rank) {
      _orders[order.id] = order;
    }
  }

  // ---- Orders & bill ---------------------------------------------------------------------------------------------

  Future<void> refresh() async {
    final id = _boundSessionId;
    if (id == null) return;
    ordersStatus = LoadStatus.loading;
    ordersError = null;
    notifyListeners();
    try {
      final fresh = await _repository.bill(id);
      if (id != _boundSessionId) return;
      for (final order in fresh.orders) {
        _mergeOrder(order);
      }
      _applyAttempt(fresh.attempt);
      if (fresh.paid) {
        _paid = true;
        _paidAt = fresh.paidAt;
      }
      ordersStatus = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      ordersStatus = LoadStatus.error;
      ordersError = e.message;
    }
    notifyListeners();
  }

  void _applyAttempt(PaymentAttempt? incoming) {
    if (incoming == null) return;
    final current = _attempt;
    if (current != null && current.id == incoming.id) {
      // Never move a confirmed attempt backwards.
      if (current.state == PaymentAttemptState.confirmed) return;
      _attempt = incoming;
    } else if (current == null ||
        !incoming.createdAt.isBefore(current.createdAt)) {
      _attempt = incoming;
    }
    // A failed or cancelled attempt is finished: the next request must carry a new operation key.
    final state = _attempt?.state;
    if (state == PaymentAttemptState.failed ||
        state == PaymentAttemptState.cancelled) {
      _payKey = null;
      _payMethod = null;
    }
  }

  // ---- Payment (Bill of the session, never per order) ------------------------------------------------------------

  /// Cash only asks the cashier to come; it never marks anything paid. QR stays pending until the provider confirms.
  Future<bool> requestPayment(PaymentMethod method) async {
    final id = _boundSessionId;
    final current = bill;
    if (_paying || id == null || current == null || _paid) return false;
    if (current.total <= 0 || current.hasPendingPayment) return false;
    if (!_context.canOrder &&
        _context.session?.status != TableSessionStatus.open) {
      return false;
    }
    _paying = true;
    if (_payKey == null || _payMethod != method) {
      _payKey = _newKey();
      _payMethod = method;
    }
    paymentState = PaymentUiState.requesting;
    paymentError = null;
    notifyListeners();
    try {
      final fresh = await _repository.requestPayment(
        sessionId: id,
        method: method,
        operationKey: _payKey!,
      );
      _applyAttempt(fresh.attempt);
      paymentState = PaymentUiState.idle;
      return true;
    } on CustomerApiException catch (e) {
      paymentState = e.outcomeUnknown
          ? PaymentUiState.unknown
          : PaymentUiState.failed;
      paymentError = e.outcomeUnknown
          ? '${e.message} Bấm "Kiểm tra lại" để xác minh trạng thái trước khi tạo yêu cầu mới.'
          : e.message;
      return false;
    } finally {
      _paying = false;
      notifyListeners();
    }
  }

  /// Read-only: asks the server what happened. Recovers an UNKNOWN request without creating a new one.
  Future<void> checkPayment() async {
    await refresh();
    final attempt = _attempt;
    if (paymentState == PaymentUiState.unknown) {
      if (attempt != null && attempt.operationKey == _payKey) {
        paymentState = PaymentUiState.idle;
        paymentError = null;
      } else {
        // The request never reached the server; the same key can be sent again safely.
        paymentState = PaymentUiState.failed;
        paymentError =
            'Yêu cầu chưa được ghi nhận. Bạn có thể gửi lại an toàn.';
      }
      notifyListeners();
    }
  }

  Future<bool> cancelPayment() async {
    final id = _boundSessionId;
    if (id == null || !(_attempt?.isPending ?? false)) return false;
    try {
      final fresh = await _repository.cancelPayment(id);
      _applyAttempt(fresh.attempt);
      _resetPayment();
      notifyListeners();
      return true;
    } on CustomerApiException catch (e) {
      paymentError = e.message;
      paymentState = PaymentUiState.failed;
      notifyListeners();
      return false;
    }
  }

  // ---- Events -----------------------------------------------------------------------------------------------------

  void onEvent(CustomerEvent event) {
    if (!_seenEvents.add(event.id)) return;
    switch (event) {
      case OrderChangedEvent():
        _mergeOrder(event.order);
      case PaymentChangedEvent():
        if (event.bill.sessionId != _boundSessionId) return;
        _applyAttempt(event.bill.attempt);
        if (event.bill.paid) {
          _paid = true;
          _paidAt = event.bill.paidAt;
        }
        if (_attempt?.state != PaymentAttemptState.pending &&
            paymentState == PaymentUiState.unknown) {
          paymentState = PaymentUiState.idle;
        }
      default:
        return;
    }
    notifyListeners();
  }

  GuestOrder? orderById(String id) => _orders[id];

  @override
  void dispose() {
    _context.removeListener(_onContextChanged);
    super.dispose();
  }
}
