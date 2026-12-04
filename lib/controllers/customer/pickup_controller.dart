import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/customer/pickup_models.dart';
import '../../models/order_creation_models.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../repositories/customer/pickup_repository.dart';
import 'customer_context_controller.dart';

enum PickupSubmitResult {
  /// The server confirmed the order.
  placed,

  /// Another submit is already running (a double tap).
  busy,

  /// Something is missing (empty cart, no slot): [PickupController.submitError] says what.
  invalid,
  needsLogin,

  /// The slot was taken, locked or closed meanwhile: slots were read again and the choice cleared.
  slotGone,

  /// The answer was lost. The order may exist: the cart is frozen until [PickupController.recoverSubmit] finds out.
  unknown,
  failed,
}

/// The pre-order of a customer: its own branch, menu, cart, slot and orders. It never reads or writes the table cart, so the two modes
/// can never be mixed. A draft survives sign-in (the controller outlives the login sheet) and never creates an order by itself.
class PickupController extends ChangeNotifier {
  PickupController(
    this._pickup,
    this._customers,
    this._context, {
    String Function()? newKey,
    DateTime Function()? clock,
  }) : _newKey = newKey ?? _randomKey,
       _clock = clock ?? DateTime.now;

  final PickupRepository _pickup;
  final CustomerRepository _customers;
  final CustomerContextController _context;
  final String Function() _newKey;
  final DateTime Function() _clock;

  static String _randomKey() {
    final random = Random.secure();
    final bytes = List.generate(
      12,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    );
    return 'pk-${bytes.join()}';
  }

  var _disposed = false;

  /// A late answer (a refresh started before the screen closed) must not touch a controller that is gone.
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  PickupCapabilities get capabilities => _pickup.capabilities;
  bool get signedIn => _context.identity != null;
  DateTime get now => _clock();

  // ---- Branch and menu ------------------------------------------------------------------------------------------------------------

  CustomerBranch? branch;
  LoadStatus menuStatus = LoadStatus.idle;
  String? menuError;
  List<Product> products = const [];
  List<Topping> toppings = const [];
  String? _menuBranch;

  List<CustomerBranch> get branches => _context.branches;

  /// A branch other than the current one while the cart holds items: the screen asks first, [chooseBranch] with `confirmed` clears the cart.
  bool branchChangeNeedsConfirm(CustomerBranch next) =>
      _cart.isNotEmpty && branch != null && branch!.id != next.id;

  Future<void> chooseBranch(CustomerBranch next, {bool confirmed = false}) {
    if (branch?.id == next.id) return loadMenu();
    if (branchChangeNeedsConfirm(next) && !confirmed) return Future.value();
    if (!cartEditable) return Future.value();
    branch = next;
    _cart.clear();
    _resetSlot();
    products = const [];
    toppings = const [];
    _menuBranch = null;
    _forgetKey();
    notifyListeners();
    return loadMenu();
  }

  Future<void> loadMenu() async {
    final target = branch;
    if (target == null) return;
    if (_menuBranch == target.id && menuStatus == LoadStatus.ready) return;
    menuStatus = LoadStatus.loading;
    menuError = null;
    notifyListeners();
    try {
      final data = await _customers.catalog(branchId: target.id);
      if (branch?.id != target.id) return;
      products = data.products;
      toppings = data.toppings;
      _menuBranch = target.id;
      menuStatus = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      if (branch?.id != target.id) return;
      menuStatus = LoadStatus.error;
      menuError = e.message;
    }
    notifyListeners();
  }

  List<Topping> allowedToppings(Product product) => [
    for (final id in product.allowedToppingIds)
      ...toppings.where((t) => t.id == id),
  ];

  // ---- Cart -----------------------------------------------------------------------------------------------------------------------

  final List<CartItem> _cart = [];
  var _lineSeq = 0;

  List<CartItem> get cart => List.unmodifiable(_cart);
  int get cartCount => _cart.fold(0, (sum, item) => sum + item.quantity);
  int get cartTotal => _cart.fold(0, (sum, item) => sum + item.totalPrice);
  bool get hasDraft => _cart.isNotEmpty;
  String note = '';

  /// The voucher the member picked for this pre-order, '' for none, and the server's preview of what it takes off (display only).
  String promotionCode = '';
  int promotionDiscount = 0;

  void setPromotion(String code, {int discount = 0}) {
    if (!cartEditable) return;
    promotionCode = code.trim().toUpperCase();
    promotionDiscount = promotionCode.isEmpty ? 0 : discount;
    notifyListeners();
  }

  /// The cart is frozen while a submit has an unknown outcome or is running: a changed payload must never reuse the pending key.
  bool get cartEditable => !unknownOutcome && !submitting;

  bool addItem(CartItem item) {
    if (!cartEditable) return false;
    final index = _cart.indexWhere(
      (e) => e.configurationKey == item.configurationKey,
    );
    if (index >= 0) {
      _cart[index] = _cart[index].copyWith(
        quantity: (_cart[index].quantity + item.quantity).clamp(1, 99),
      );
    } else {
      _cart.add(item.copyWith(id: 'pk-line-${++_lineSeq}'));
    }
    notifyListeners();
    return true;
  }

  bool replaceItem(String id, CartItem replacement) {
    if (!cartEditable) return false;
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
    notifyListeners();
    return true;
  }

  bool setQuantity(String id, int quantity) {
    if (!cartEditable) return false;
    final index = _cart.indexWhere((e) => e.id == id);
    if (index < 0) return false;
    if (quantity <= 0) {
      _cart.removeAt(index);
    } else {
      _cart[index] = _cart[index].copyWith(quantity: quantity.clamp(1, 99));
    }
    notifyListeners();
    return true;
  }

  void setNote(String value) {
    if (!cartEditable) return;
    note = value;
  }

  /// Empties the draft (the screen confirms first when it holds items).
  void clearCart() {
    if (!cartEditable) return;
    _cart.clear();
    note = '';
    promotionCode = '';
    promotionDiscount = 0;
    _resetSlot();
    _forgetKey();
    notifyListeners();
  }

  // ---- Slots ----------------------------------------------------------------------------------------------------------------------

  late DateTime day = _dateOnly(_clock());
  PickupSlots? slots;
  LoadStatus slotsStatus = LoadStatus.idle;
  String? slotsError;
  DateTime? selectedSlot;
  var _slotsRequest = 0;

  static DateTime _dateOnly(DateTime v) => DateTime(v.year, v.month, v.day);

  void _resetSlot() {
    slots = null;
    slotsStatus = LoadStatus.idle;
    slotsError = null;
    selectedSlot = null;
  }

  /// The slot the customer chose, as the server last described it.
  PickupSlot? get chosenSlot {
    final start = selectedSlot;
    if (start == null) return null;
    for (final slot in slots?.slots ?? const <PickupSlot>[]) {
      if (slot.start == start) return slot;
    }
    return null;
  }

  Future<void> selectDay(DateTime value) {
    day = _dateOnly(value);
    selectedSlot = null;
    return loadSlots();
  }

  /// Reads the slots again. A slot the customer chose that is no longer available is dropped (never kept as if it were free).
  Future<void> loadSlots() async {
    final target = branch;
    if (target == null) return;
    final request = ++_slotsRequest;
    slotsStatus = LoadStatus.loading;
    slotsError = null;
    notifyListeners();
    try {
      final result = await _pickup.slots(target.id, day);
      if (request != _slotsRequest || branch?.id != target.id) return;
      slots = result;
      slotsStatus = LoadStatus.ready;
      final chosen = selectedSlot;
      if (chosen != null &&
          !result.slots.any((s) => s.start == chosen && s.available)) {
        selectedSlot = null;
      }
    } on CustomerApiException catch (e) {
      if (request != _slotsRequest) return;
      slotsStatus = LoadStatus.error;
      slotsError = e.message;
    }
    notifyListeners();
  }

  /// "Sớm nhất": the first slot the server says is free today (or the chosen day).
  void chooseEarliest() {
    final first = slots?.earliest;
    if (first != null) chooseSlot(first);
  }

  bool chooseSlot(PickupSlot slot) {
    if (!slot.available || !cartEditable) return false;
    selectedSlot = slot.start;
    notifyListeners();
    return true;
  }

  // ---- Submit ---------------------------------------------------------------------------------------------------------------------

  var submitting = false;
  String? submitError;
  PickupOrder? placed;

  /// A submit whose answer was lost: the order may exist. The cart stays frozen and the same key is reused until [recoverSubmit] knows.
  bool unknownOutcome = false;
  String? _key, _keySignature;

  void _forgetKey() {
    if (unknownOutcome) return;
    _key = _keySignature = null;
  }

  PickupSubmission? _submission() {
    final target = branch, start = selectedSlot;
    if (target == null || start == null || _cart.isEmpty) return null;
    return PickupSubmission(
      branchId: target.id,
      slotStart: start,
      note: note.trim(),
      operationKey: _key ?? '',
      lines: [
        for (final item in _cart)
          PickupLine(
            productId: item.product.id,
            name: item.product.name,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            optionLabels: GuestOrderLine.fromCart(item).optionLabels,
            optionIds: item.product.backendOptions
                ? item.backendOptionIds
                : const [],
            note: item.note.trim(),
          ),
      ],
    );
  }

  Future<PickupSubmitResult> submit() async {
    if (submitting) return PickupSubmitResult.busy;
    if (!signedIn) return PickupSubmitResult.needsLogin;
    submitError = null;
    final draft = _submission();
    if (!capabilities.create) {
      submitError =
          'Đặt trước chưa mở ở bản này. Bạn có thể xem khung giờ và các đơn đã có.';
      notifyListeners();
      return PickupSubmitResult.invalid;
    }
    if (draft == null) {
      submitError = _cart.isEmpty
          ? 'Giỏ đặt trước đang trống.'
          : 'Hãy chọn giờ lấy món.';
      notifyListeners();
      return PickupSubmitResult.invalid;
    }
    // One key per payload: a changed payload gets a new key, an unchanged one (retry) keeps it.
    final signature = PickupSubmission(
      branchId: draft.branchId,
      slotStart: draft.slotStart,
      lines: draft.lines,
      operationKey: '',
      note: draft.note,
      promotionCode: promotionCode,
    ).signature;
    if (_key == null || _keySignature != signature) {
      _key = _newKey();
      _keySignature = signature;
    }
    final submission = PickupSubmission(
      branchId: draft.branchId,
      slotStart: draft.slotStart,
      lines: draft.lines,
      operationKey: _key!,
      note: draft.note,
      promotionCode: promotionCode,
    );
    submitting = true;
    notifyListeners();
    try {
      final order = await _pickup.createOrder(submission);
      _adopt(order);
      return PickupSubmitResult.placed;
    } on CustomerApiException catch (e) {
      submitError = e.message;
      if (e.outcomeUnknown) {
        unknownOutcome = true;
        return PickupSubmitResult.unknown;
      }
      if (e.code == 'pickup.slot_full' ||
          e.code == 'pickup.slot_locked' ||
          e.code == 'pickup.slot_invalid' ||
          e.code == 'pickup.invalid_slot' ||
          e.code == 'pickup.too_far_ahead') {
        selectedSlot = null;
        _key = _keySignature = null;
        unawaited(loadSlots());
        return PickupSubmitResult.slotGone;
      }
      if (e.code == 'pickup.key_reused') {
        _key = _keySignature = null;
      }
      if (e.code == 'auth.required' || e.code == 'auth.expired') {
        return PickupSubmitResult.needsLogin;
      }
      return PickupSubmitResult.failed;
    } finally {
      submitting = false;
      notifyListeners();
    }
  }

  /// After a lost answer: asks the server whether the order exists. True when it is now known (found or never created).
  Future<bool> recoverSubmit() async {
    final key = _key;
    if (!unknownOutcome || key == null) return true;
    if (!_pickup.supportsKeyLookup) {
      // No lookup by key on the server: the safe way is to send the same request again. Same key and same payload give back the same order.
      unknownOutcome = false;
      submitError =
          'Chưa rõ đơn đã được tạo chưa. Bấm đặt lại: cùng một mã giao dịch nên không bao giờ tạo trùng đơn.';
      notifyListeners();
      return true;
    }
    try {
      final found = await _pickup.findByKey(key);
      if (found != null) {
        _adopt(found);
      } else {
        // The server never saw it: the same key stays, so a retry cannot create two orders.
        unknownOutcome = false;
        submitError = 'Đơn chưa được tạo. Bạn có thể gửi lại.';
      }
      notifyListeners();
      return true;
    } on CustomerApiException catch (e) {
      submitError = e.message;
      notifyListeners();
      return false;
    }
  }

  void _adopt(PickupOrder order) {
    placed = order;
    unknownOutcome = false;
    submitError = null;
    _upsert(order);
    _cart.clear();
    note = '';
    promotionCode = '';
    promotionDiscount = 0;
    _resetSlot();
    _key = _keySignature = null;
  }

  void clearPlaced() {
    placed = null;
    notifyListeners();
  }

  // ---- Orders ---------------------------------------------------------------------------------------------------------------------

  List<PickupOrder> orders = const [];
  LoadStatus ordersStatus = LoadStatus.idle;
  String? ordersError;

  List<PickupOrder> get activeOrders => [
    for (final o in orders)
      if (o.stage.active) o,
  ];
  List<PickupOrder> get pastOrders => [
    for (final o in orders)
      if (!o.stage.active) o,
  ];

  String branchLabel(PickupOrder order) {
    if (order.branchName != null) return order.branchName!;
    for (final b in branches) {
      if (b.id == order.branchId) return b.name;
    }
    return 'Chi nhánh';
  }

  void _upsert(PickupOrder order) {
    final list = [...orders];
    final i = list.indexWhere((o) => o.id == order.id);
    if (i >= 0) {
      list[i] = order;
    } else {
      list.insert(0, order);
    }
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    orders = list;
  }

  /// Reads the customer's pickup orders. Without a sign-in there is nothing to read (and nothing is invented).
  Future<void> refreshOrders({bool silent = false}) async {
    if (!signedIn || !capabilities.viewOrders) {
      orders = const [];
      ordersStatus = LoadStatus.idle;
      notifyListeners();
      return;
    }
    if (!silent || orders.isEmpty) {
      ordersStatus = LoadStatus.loading;
      ordersError = null;
      notifyListeners();
    }
    try {
      orders = await _pickup.myOrders();
      ordersStatus = LoadStatus.ready;
      ordersError = null;
    } on CustomerApiException catch (e) {
      // Keep what was shown: a failed refresh never empties the list.
      ordersStatus = LoadStatus.error;
      ordersError = e.message;
    }
    notifyListeners();
  }

  Future<PickupOrder?> refreshOrder(String id) async {
    try {
      final order = await _pickup.order(id);
      _upsert(order);
      notifyListeners();
      return order;
    } on CustomerApiException catch (e) {
      ordersError = e.message;
      notifyListeners();
      return null;
    }
  }

  PickupOrder? orderById(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  /// The customer signed out: orders and anything private go; the draft cart stays on the phone but never reaches the server unsigned.
  void onSignedOut() {
    orders = const [];
    ordersStatus = LoadStatus.idle;
    attempts.clear();
    placed = null;
    _resetSlot();
    notifyListeners();
  }

  // ---- Payment --------------------------------------------------------------------------------------------------------------------

  final attempts = <String, PickupPaymentAttempt>{};
  var paying = false;
  String? payError;

  /// Starts (or shows) the online payment of an unpaid order. The order becomes paid only when a later read says so.
  Future<PickupPaymentAttempt?> startPayment(String orderId) async {
    if (paying) return attempts[orderId];
    if (!capabilities.pay) {
      payError = 'Thanh toán đặt trước chưa mở ở bản này.';
      notifyListeners();
      return null;
    }
    paying = true;
    payError = null;
    notifyListeners();
    try {
      final attempt = await _pickup.startPayment(orderId);
      attempts[orderId] = attempt;
      return attempt;
    } on CustomerApiException catch (e) {
      payError = e.message;
      unawaited(refreshOrder(orderId));
      return null;
    } finally {
      paying = false;
      notifyListeners();
    }
  }

  /// Asks the provider about the attempt, then reads the order: the only way an order is ever shown as paid. The attempt goes first
  /// because asking the provider is what can turn a late webhook into a paid order on the server.
  Future<void> checkPayment(String orderId) async {
    try {
      final attempt = await _pickup.verifyPayment(orderId);
      if (attempt != null) attempts[orderId] = attempt;
    } on CustomerApiException catch (e) {
      payError = e.message;
    }
    await refreshOrder(orderId);
    notifyListeners();
  }

  Future<bool> cancelOrder(String orderId) async {
    try {
      final order = await _pickup.cancel(orderId);
      _upsert(order);
      payError = null;
      notifyListeners();
      return true;
    } on CustomerApiException catch (e) {
      payError = e.message;
      unawaited(refreshOrder(orderId));
      notifyListeners();
      return false;
    }
  }
}
