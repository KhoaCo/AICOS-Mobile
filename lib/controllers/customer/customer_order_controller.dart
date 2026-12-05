import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/order_creation_models.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../repositories/customer/main_voucher_repository.dart';
import 'customer_context_controller.dart';

enum SubmitState { idle, submitting, unknown, failed }

enum PaymentUiState { idle, requesting, unknown, failed }

enum AddResult {
  added,
  notScanned,
  locked,

  /// Shared cart only: the server did not take the change (see [CustomerOrderController.cartNotice]).
  failed,
}

/// Cart + orders + the session bill for the table session of [CustomerContextController].
/// Cart and orders are scoped to one session id; submit and payment keys are reused for the same payload (idempotent retry).
///
/// With the real Backend ([CustomerCapabilities.sharedCart]) the cart is not a private list: it belongs to the table and lives on the server,
/// everybody sitting there sees and edits it, and the order is made from it. Then [cart] is a view of the last cart the server sent,
/// every change goes to the server first (absolute quantities, safe to repeat) and the checkout says which cart version the guest reviewed.
class CustomerOrderController extends ChangeNotifier {
  CustomerOrderController(
    this._repository,
    this._context, {
    String Function()? newKey,
    Product? Function(String productId)? productResolver,
  }) : _newKey = newKey ?? _defaultKey,
       _productResolver = productResolver {
    _context.hasActivity = () => hasActivity;
    _context.addListener(_onContextChanged);
  }

  final CustomerRepository _repository;
  final CustomerContextController _context;
  final String Function() _newKey;
  final Product? Function(String productId)? _productResolver;
  static var _keySeq = 0;
  static String _defaultKey() =>
      'op-${DateTime.now().microsecondsSinceEpoch}-${++_keySeq}';

  final List<CartItem> _cart = [];
  var _lineSeq = 0;

  /// The cart of the table as the server last sent it (shared cart only).
  SharedCart? _server;

  /// True while a change of the shared cart is on its way to the server.
  bool cartSyncing = false;

  /// Why the last cart change or refresh failed, in words for the guest; null when the cart is in sync.
  String? cartNotice;
  CartItem? pendingSelection;

  /// "Ghi chú cho đơn hàng": one note for the whole order, sent with the cart.
  String orderNote = '';

  /// The voucher (code) the signed-in member picked for this order, '' for none. Only an owned voucher can be picked; the server checks it
  /// again and takes the discount when the order is saved.
  String promotionCode = '';

  /// The server's preview of [promotionCode] on the cart, for display only.
  int promotionDiscount = 0;

  void setPromotion(String code, {int discount = 0}) {
    final next = code.trim().toUpperCase();
    if (next == promotionCode && discount == promotionDiscount) return;
    promotionCode = next;
    promotionDiscount = next.isEmpty ? 0 : discount;
    if (submitState != SubmitState.unknown) _resetSubmit();
    notifyListeners();
  }

  String? _boundSessionId;
  String? _boundIdentity;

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

  /// The cart is the table's cart on the server (real Backend) instead of a list on this phone (Demo).
  bool get sharedMode => _repository.capabilities.sharedCart;

  /// The version of the shared cart the guest is looking at: sent with the order so that an order never contains items the guest did not see.
  String? get cartVersion => _server?.version;

  List<CartItem> get cart =>
      sharedMode ? List.unmodifiable(_sharedItems()) : List.unmodifiable(_cart);
  int get cartCount => sharedMode
      ? (_server?.itemCount ?? 0)
      : _cart.fold(0, (sum, item) => sum + item.quantity);
  int get cartTotal => sharedMode
      ? (_server?.total ?? 0)
      : _cart.fold(0, (sum, item) => sum + item.totalPrice);

  List<GuestOrder> get orders =>
      (_orders.values.toList()..sort((a, b) => b.round.compareTo(a.round)));

  /// Paid orders of tables this person has already left on this phone, newest first (memory only).
  final List<GuestOrder> _finished = [];
  List<GuestOrder> get finishedOrders => List.unmodifiable(_finished);

  /// The tables (sessions) this person left on this phone after they were paid: their notifications stay readable.
  final Set<String> _finishedSessions = {};
  var _leavingDone = false;
  Set<String> get finishedSessions => Set.unmodifiable(_finishedSessions);

  /// Once the cashier (or the guest online) has been paid for everything and every drink is on the table, or the table was closed, the
  /// phone is done with this table: it leaves it, so the next scan (this table or another one) starts a new sitting.
  void _leaveIfDone() {
    final session = _context.session;
    if (session == null || session.id != _boundSessionId) return;
    if (_submitting || submitState == SubmitState.unknown) return;
    final closed = session.status == TableSessionStatus.closed;
    final settled =
        _paid &&
        _orders.isNotEmpty &&
        _orders.values.every(
          (o) =>
              o.status == GuestOrderStatus.served ||
              o.status == GuestOrderStatus.cancelled,
        );
    if (!closed && !settled) return;
    if (closed && _orders.isNotEmpty && !_paid) return;
    _leavingDone = true;
    _context.leavePaidTable();
  }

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

  // Orders that are all paid are finished business: they never hold the phone at the old table.
  bool get hasActivity =>
      cartCount > 0 ||
      (_orders.isNotEmpty && !_paid) ||
      (_attempt != null && !_paid) ||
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
    final who = _context.identity?.id;
    // Each person at the table sees only their own cart and orders: signing in or out at the same table shows another person's.
    if (id == _boundSessionId && who == _boundIdentity) {
      _leaveIfDone();
      return;
    }
    // The paid orders of the table this person just left stay on the phone under "Lịch sử"; another person never sees them.
    final leftDone = _leavingDone;
    _leavingDone = false;
    if (who != _boundIdentity) {
      _finished.clear();
      _finishedSessions.clear();
    } else if (_paid && _orders.isNotEmpty) {
      _finished.insertAll(0, orders);
    }
    if (who == _boundIdentity && leftDone && _boundSessionId != null) {
      _finishedSessions.add(_boundSessionId!);
    }
    _boundSessionId = id;
    _boundIdentity = who;
    _cart.clear();
    _server = null;
    cartNotice = null;
    _orders.clear();
    _attempt = null;
    _paid = false;
    _paidAt = null;
    _resetSubmit();
    _resetPayment();
    notifyListeners();
    if (id != null) {
      refresh();
      if (sharedMode) refreshCart();
    }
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

  // ---- Shared cart (real Backend) -----------------------------------------------------------------------------------

  /// A cart line of the server as something the cart screen can show. The catalog product is used when it is known (names, options);
  /// otherwise the line is built from what the server said about it, so a menu that changed never hides a line of the cart.
  List<CartItem> _sharedItems() => [
    for (final line in _server?.lines ?? const <SharedCartLine>[])
      _itemOf(line),
  ];

  CartItem _itemOf(SharedCartLine line) {
    final product =
        _productResolver?.call(line.productId) ??
        Product(
          id: line.productId,
          name: line.productName,
          category: ProductCategory.other,
          price: line.unitPrice,
          description: '',
          icon: '☕',
          available: true,
          sizes: const [],
          allowedToppingIds: const [],
          supportsSugar: false,
          supportsIce: false,
          backendOptions: true,
          optionGroups: [
            if (line.optionIds.isNotEmpty)
              ProductOptionGroup(
                id: '${line.lineId}-options',
                name: 'Tùy chọn',
                minSelect: 0,
                maxSelect: line.optionIds.length,
                options: [
                  for (var i = 0; i < line.optionIds.length; i++)
                    Topping(
                      id: line.optionIds[i],
                      name: i < line.optionLabels.length
                          ? line.optionLabels[i]
                          : '',
                      price: 0,
                    ),
                ],
              ),
          ],
        );
    return CartItem(
      id: line.lineId,
      product: product,
      size: product.sizes.isNotEmpty
          ? product.sizes.first
          : const ProductSize(name: '', extraPrice: 0),
      quantity: line.quantity,
      toppings: const [],
      note: line.note,
      backendOptionIds: line.optionIds,
    );
  }

  static bool _sameChoice(SharedCartLine line, CartItem item) =>
      line.productId == item.product.id &&
      line.note.trim() == item.note.trim() &&
      ({...line.optionIds}.difference({...item.selectedOptionIds}).isEmpty &&
          {...item.selectedOptionIds}.difference({...line.optionIds}).isEmpty);

  /// Reads the cart of the table again (other phones may have changed it). Never throws; a failure is shown in [cartNotice].
  Future<void> refreshCart() async {
    final id = _boundSessionId;
    if (!sharedMode || id == null || cartSyncing) return;
    try {
      final fresh = await _repository.sharedCart(id);
      if (id != _boundSessionId) return;
      _server = fresh;
      cartNotice = null;
    } on CustomerApiException catch (e) {
      cartNotice = e.message;
    }
    notifyListeners();
  }

  /// Runs one change of the shared cart and keeps the cart the server answers with. A refused change leaves the cart as it was.
  Future<bool> _change(Future<SharedCart> Function() call) async {
    final id = _boundSessionId;
    if (id == null) return false;
    cartSyncing = true;
    notifyListeners();
    try {
      final fresh = await call();
      if (id != _boundSessionId) return false;
      _server = fresh;
      cartNotice = null;
      if (submitState == SubmitState.failed) _resetSubmit();
      return true;
    } on CustomerApiException catch (e) {
      cartNotice = e.message;
      return false;
    } finally {
      cartSyncing = false;
      notifyListeners();
    }
  }

  /// Adds a choice to the cart of the table (real Backend), or to the private cart (Demo). The quantity the server stores is absolute: the
  /// cart is read again right before, so what another phone just changed is not overwritten, and a repeated request changes nothing.
  Future<AddResult> addItem(CartItem item) async {
    if (!sharedMode) return addToCart(item);
    final session = _context.session;
    if (session == null) return AddResult.notScanned;
    if (!canOrderMore || !cartEditable) return AddResult.locked;
    pendingSelection = null;
    final ok = await _change(() async {
      final latest = await _repository.sharedCart(session.id);
      final same = latest.lines.where((l) => _sameChoice(l, item));
      final already = same.isEmpty ? 0 : same.first.quantity;
      return _repository.upsertSharedCartLine(
        sessionId: session.id,
        productId: item.product.id,
        quantity: (already + item.quantity).clamp(1, 99),
        note: item.note.trim(),
        optionIds: item.selectedOptionIds,
      );
    });
    return ok ? AddResult.added : AddResult.failed;
  }

  /// Changes the quantity of a line (0 removes it).
  Future<bool> setQuantity(String id, int quantity) async {
    if (!sharedMode) return changeQuantity(id, quantity);
    final session = _context.session;
    if (session == null || !cartEditable) return false;
    return _change(
      () => _repository.setSharedCartQuantity(
        sessionId: session.id,
        lineId: id,
        quantity: quantity.clamp(0, 99),
      ),
    );
  }

  /// Replaces a line by an edited choice. The new choice is written first, so a failure in the middle never loses the guest's item.
  Future<bool> editItem(String id, CartItem replacement) async {
    if (!sharedMode) return updateItem(id, replacement);
    final session = _context.session;
    if (session == null || !cartEditable || !canOrderMore) return false;
    return _change(() async {
      final latest = await _repository.sharedCart(session.id);
      final sameNew = latest.lines.where((l) => _sameChoice(l, replacement));
      final alreadyNew = sameNew.isEmpty ? 0 : sameNew.first.quantity;
      final sameLineAsOld = sameNew.isNotEmpty && sameNew.first.lineId == id;
      var cart = await _repository.upsertSharedCartLine(
        sessionId: session.id,
        productId: replacement.product.id,
        quantity: ((sameLineAsOld ? 0 : alreadyNew) + replacement.quantity)
            .clamp(1, 99),
        note: replacement.note.trim(),
        optionIds: replacement.selectedOptionIds,
      );
      final newLineId = cart.lines
          .where((l) => _sameChoice(l, replacement))
          .map((l) => l.lineId)
          .firstOrNull;
      if (newLineId != id && cart.lines.any((l) => l.lineId == id)) {
        cart = await _repository.setSharedCartQuantity(
          sessionId: session.id,
          lineId: id,
          quantity: 0,
        );
      }
      return cart;
    });
  }

  // ---- Submit (idempotent) -------------------------------------------------------------------------------------

  void setOrderNote(String value) {
    if (value == orderNote) return;
    orderNote = value;
    // A different payload must not reuse an old operation key.
    if (submitState != SubmitState.unknown) _resetSubmit();
    notifyListeners();
  }

  String get _cartSignature => sharedMode
      ? 'v:${_server?.version ?? ''}#${orderNote.trim()}#$promotionCode'
      : [
          for (final item in _cart)
            '${item.configurationKey}x${item.quantity}@${item.unitPrice}',
          '#${orderNote.trim()}',
          '#$promotionCode',
        ].join(';');

  /// Sends the cart once. A repeat tap, retry or lost ACK reuses the same operation key; an UNKNOWN result is
  /// recovered from the server before anything new is sent.
  Future<GuestOrder?> submit() async {
    if (_submitting || cartCount == 0) return null;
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
        lines: [for (final item in cart) GuestOrderLine.fromCart(item)],
        note: orderNote.trim(),
        cartVersion: sharedMode ? _server?.version : null,
        promotionCode: promotionCode.isEmpty ? null : promotionCode,
      );
      return _accept(order);
    } on CustomerApiException catch (raw) {
      final e = MainVoucherRepository.translate(
        raw,
        codeSent: promotionCode.isNotEmpty,
      );
      submitState = e.outcomeUnknown ? SubmitState.unknown : SubmitState.failed;
      submitError = e.outcomeUnknown
          ? '${e.message} Bấm "Kiểm tra và gửi lại" để xác minh trước khi gửi.'
          : e.message;
      if (sharedMode && !e.outcomeUnknown) {
        // The cart or the orders of the table changed under the guest: show what is really there before anything is sent again.
        await refreshCart();
        if (e.code == 'qr.cart_empty') await refresh();
      }
      return null;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  /// Called after an order was accepted (the hub uses it to refresh a signed-in member's history).
  VoidCallback? onOrderPlaced;

  GuestOrder _accept(GuestOrder order) {
    _mergeOrder(order);
    onOrderPlaced?.call();
    _cart.clear();
    if (sharedMode) {
      _server = SharedCart(
        sessionId: order.sessionId,
        lines: const [],
        version: '',
        total: 0,
      );
      cartNotice = null;
    }
    orderNote = '';
    promotionCode = '';
    promotionDiscount = 0;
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
    _leaveIfDone();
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
        if (event.order.sessionId != _boundSessionId) return;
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
    _leaveIfDone();
  }

  GuestOrder? orderById(String id) {
    final here = _orders[id];
    if (here != null) return here;
    for (final o in _finished) {
      if (o.id == id) return o;
    }
    return null;
  }

  @override
  void dispose() {
    _context.removeListener(_onContextChanged);
    super.dispose();
  }
}
