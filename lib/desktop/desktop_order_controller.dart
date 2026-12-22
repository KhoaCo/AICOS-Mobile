import 'dart:async';

import 'package:flutter/foundation.dart';

import '../controllers/create_order_controller.dart';
import '../controllers/order_request_identity.dart';
import '../models/authentication_models.dart';
import '../models/main_customer_lookup.dart';
import '../models/main_operations.dart';
import '../models/order_creation_models.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/product_catalog_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/display_formatters.dart';
import 'desktop_takeaway_controller.dart' show takeawayNote;
import 'recovery_journal.dart';

/// What is known about the customer of a takeaway or counter order from the phone they gave.
enum CustomerLookup {
  /// No phone, or not a whole number yet.
  none,
  checking,

  /// The phone belongs to one member ("khách quen"): the order is linked to them.
  member,

  /// Nobody has this phone ("khách lạ").
  stranger,

  /// More than one member has this phone: none is picked.
  shared,

  /// The Backend could not be asked; the order can still be sent.
  failed,
}

/// The state of the voucher code typed for the order.
enum VoucherState { none, checking, applied, rejected }

/// Ordering at a table on the real Backend: the branch menu, the cart (the controller the phone app uses), and sending the order.
///
/// One cart is one request identity: an unchanged cart always carries the same `Idempotency-Key`. When the Backend's answer does not come
/// back, the order may or may not exist, so the cart is **locked** (nothing can be added, removed or retargeted) and the only way forward
/// is to send the very same request again, to check the table's bill, or to release the lock after the cashier has checked the bill.
/// A definite refusal (4xx) keeps the cart and explains why.
class DesktopOrderController extends ChangeNotifier {
  DesktopOrderController({
    required this.operations,
    required this.branchId,
    required ProductCatalogRepository catalog,
    required this.journal,
    this.onExpired,
    this.onOrdered,
  }) : menu = CreateOrderController(
         useDynamicCategories: true,
         products: catalog,
       );

  final MainOperationsRepository operations;
  final String branchId;

  /// Every order is written here before it is sent and removed on a definite answer, so a restart still knows it may exist.
  final RecoveryJournal journal;
  final VoidCallback? onExpired;

  /// Called after the Backend saved an order, so the tables and bills are read again.
  final VoidCallback? onOrdered;
  final CreateOrderController menu;

  MainDiningTable? table;

  /// A takeaway order: no table, no session, no guest count; the customer's name is what the order is found by at pickup.
  bool takeaway = false;

  /// A takeaway order taken at the counter ("Đơn tại quầy"): the Backend has no type of its own for it, so it is a takeaway order whose
  /// note says so. The customer's name is optional (the drink is handed over at once), where a takeaway order needs it.
  bool counter = false;
  String customerName = '';

  /// The open session of the table when the order was started: the Backend refuses the order if the table's session is not this one.
  String? sessionId;
  int guests = 1;
  bool submitting = false;

  /// A narrow window shows the menu or the cart, one at a time; the choice survives a resize.
  bool showCart = false;
  String? notice;
  String? problem;

  /// The last send got no answer: the order may exist. The cart is locked until it is sent again, checked, or released.
  String? uncertain;
  bool _menuRequested = false;
  bool _disposed = false;
  final OrderRequestIdentity _identity = OrderRequestIdentity();
  List<CartItem>? _pendingItems;

  bool get locked => uncertain != null || submitting;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// An order for this table is waiting for an answer (this run or a previous one): a new one cannot be started.
  PendingCommand? pendingFor(MainDiningTable t) {
    final actor = operations.identity.user?.id;
    if (actor == null) return null;
    return journal
        .forActor(actor, branchId)
        .where((e) => e.kind == PendingKind.order && e.subjectId == t.id)
        .firstOrNull;
  }

  /// A takeaway order is waiting for an answer (this run or a previous one): another one could double it.
  PendingCommand? pendingForTakeaway() {
    final actor = operations.identity.user?.id;
    if (actor == null) return null;
    return journal
        .forActor(actor, branchId)
        .where(
          (e) => e.kind == PendingKind.order && e.subjectId == _takeawaySubject,
        )
        .firstOrNull;
  }

  static const _takeawaySubject = 'takeaway';
  static const maxNameLength = 60;

  bool get nameValid {
    final name = customerName.trim();
    return name.length <= maxNameLength;
  }

  bool get canSend =>
      (takeaway
          ? nameValid &&
                phoneValid &&
                lookup != CustomerLookup.checking &&
                !voucherPending &&
                voucherState != VoucherState.checking &&
                pendingForTakeaway() == null
          : table != null && table!.canOrder && pendingFor(table!) == null) &&
      menu.cart.isNotEmpty &&
      menu.cartValidationError == null &&
      !submitting &&
      uncertain == null;

  /// Reads the menu once (and again on demand). A failed read keeps the empty menu and says so.
  Future<void> loadMenu({bool force = false}) async {
    if (_menuRequested && !force) return;
    _menuRequested = true;
    try {
      await menu.loadCatalog();
    } on SessionExpiredException {
      onExpired?.call();
    }
  }

  /// True when the cart has lines for another table (or session): retargeting then needs the cashier's decision.
  bool needsDecisionFor(MainDiningTable next, String? nextSessionId) =>
      menu.cart.isNotEmpty &&
      (takeaway || table?.id != next.id || sessionId != nextSessionId);

  /// Points the order at a table. With lines already in the cart for another table the caller must have asked first ([clearCart]).
  bool target(MainDiningTable next, {String? session}) {
    if (locked) return false;
    if (needsDecisionFor(next, session)) return false;
    takeaway = false;
    counter = false;
    table = next;
    sessionId = session;
    notice = null;
    problem = null;
    _notify();
    return true;
  }

  /// Switches to a takeaway order. With lines in the cart for a table the caller asks first ([clearCart]) and calls this again.
  /// [atCounter] makes it a counter order. Switching between the two kinds keeps the cart (both are takeaway orders without a table).
  bool startTakeaway({bool atCounter = false}) {
    if (locked) return false;
    if (!takeaway && menu.cart.isNotEmpty) return false;
    takeaway = true;
    counter = atCounter;
    table = null;
    sessionId = null;
    notice = null;
    problem = null;
    _notify();
    return true;
  }

  void setCustomerName(String value) {
    if (locked) return;
    customerName = value;
    _notify();
  }

  // ---- Who the customer is (takeaway and counter orders) ----------------------------------------------------------------------------

  /// The customer's contact as typed: a phone or an email. Optional; once it is whole the Backend is asked whether it belongs to a
  /// member, and the order is linked to them for their points.
  String customerPhone = '';
  CustomerLookup lookup = CustomerLookup.none;

  /// The member the phone belongs to ([lookup] is [CustomerLookup.member]); the order is linked to them.
  MainCustomerMatch? member;
  Timer? _lookupTimer;
  int _lookupRun = 0;

  /// The contact is an email (it has an "@").
  bool get contactIsEmail => isEmailContact(customerPhone);

  String get phoneDigits => contactIsEmail ? '' : normalizePhone(customerPhone);

  String get customerEmail =>
      contactIsEmail ? customerPhone.trim().toLowerCase() : '';

  /// The contact may stay empty; once something is typed it has to be a whole phone number or email.
  bool get phoneValid => customerContactProblem(customerPhone) == null;

  void setCustomerPhone(String value) {
    if (locked) return;
    customerPhone = value;
    _lookupTimer?.cancel();
    _lookupRun++;
    member = null;
    lookup = CustomerLookup.none;
    // A voucher checked for another customer has to be checked again.
    if (voucherState == VoucherState.applied) _forgetVoucher(keepCode: true);
    if (customerPhone.trim().isNotEmpty && phoneValid) {
      // Nothing is sent while the answer is awaited: the order would go out without the member.
      lookup = CustomerLookup.checking;
      _lookupTimer = Timer(const Duration(milliseconds: 350), lookupCustomer);
    }
    _notify();
  }

  /// Asks the Backend who owns the phone. An answer that no longer matches what is typed is dropped.
  Future<void> lookupCustomer() async {
    if (!phoneValid || customerPhone.trim().isEmpty) return;
    _lookupTimer?.cancel();
    final run = ++_lookupRun;
    lookup = CustomerLookup.checking;
    _notify();
    try {
      final found = contactIsEmail
          ? await operations.findCustomersByEmail(customerEmail)
          : await operations.findCustomersByPhone(phoneDigits);
      if (run != _lookupRun) return;
      if (found.length == 1) {
        member = found.single;
        lookup = CustomerLookup.member;
        if (customerName.trim().isEmpty) customerName = member!.name;
      } else {
        lookup = found.isEmpty
            ? CustomerLookup.stranger
            : CustomerLookup.shared;
      }
    } on SessionExpiredException {
      if (run != _lookupRun) return;
      lookup = CustomerLookup.failed;
      onExpired?.call();
    } on Exception {
      if (run != _lookupRun) return;
      lookup = CustomerLookup.failed;
    }
    _notify();
  }

  // ---- Voucher ----------------------------------------------------------------------------------------------------------------------

  /// The voucher code as typed. It is sent with the order only after the Backend accepted it for this cart ([voucherState] applied).
  String voucherCode = '';
  VoucherState voucherState = VoucherState.none;
  MainVoucherQuote? quote;
  String? voucherMessage;

  /// A code is typed but the Backend has not accepted it: the order waits, so a code is never dropped without the cashier seeing it.
  bool get voucherPending =>
      voucherCode.trim().isNotEmpty && voucherState != VoucherState.applied;

  /// The cart changed after the code was checked: the Backend works the discount out again when the order is created.
  bool get voucherStale =>
      voucherState == VoucherState.applied &&
      quote != null &&
      quote!.orderAmount != menu.totalPrice;

  void setVoucherCode(String value) {
    if (locked) return;
    voucherCode = value;
    if (voucherState != VoucherState.none) _forgetVoucher(keepCode: true);
    _notify();
  }

  void _forgetVoucher({required bool keepCode}) {
    voucherState = VoucherState.none;
    quote = null;
    voucherMessage = null;
    if (!keepCode) voucherCode = '';
  }

  void clearVoucher() {
    if (locked) return;
    _forgetVoucher(keepCode: false);
    _notify();
  }

  /// Asks the Backend what the code takes off the cart. Nothing is used up yet; the voucher is redeemed when the order is created.
  Future<void> applyVoucher() async {
    final code = voucherCode.trim();
    if (locked || code.isEmpty || voucherState == VoucherState.checking) return;
    if (menu.cart.isEmpty) {
      voucherState = VoucherState.rejected;
      voucherMessage = 'Thêm món vào giỏ trước khi áp mã.';
      _notify();
      return;
    }
    voucherState = VoucherState.checking;
    voucherMessage = null;
    _notify();
    try {
      final result = await operations.quoteVoucher(
        code: code,
        amount: menu.totalPrice,
        branchId: branchId,
        customerId: lookup == CustomerLookup.member ? member?.userId : null,
      );
      if (code != voucherCode.trim()) return;
      quote = result;
      voucherState = VoucherState.applied;
    } on SessionExpiredException {
      _forgetVoucher(keepCode: true);
      onExpired?.call();
    } on MainBackendException catch (e) {
      if (code != voucherCode.trim()) return;
      voucherState = VoucherState.rejected;
      voucherMessage = _voucherReason(e);
    } on Exception {
      if (code != voucherCode.trim()) return;
      voucherState = VoucherState.rejected;
      voucherMessage = 'Chưa kiểm tra được mã. Thử lại sau ít giây.';
    }
    _notify();
  }

  static String _voucherReason(MainBackendException e) =>
      switch (e.statusCode) {
        404 => 'Không có mã này hoặc mã không dùng được ở chi nhánh này.',
        final int status when status < 500 && e.message.isNotEmpty => e.message,
        _ => 'Chưa kiểm tra được mã. Thử lại sau ít giây.',
      };

  bool _requoting = false;

  /// The cart changed after the code was accepted: the Backend is asked again, so the discount on screen is the one the order will get.
  /// A code that no longer fits the cart (below its minimum, say) stops the order until it is removed or the cart is fixed.
  Future<void> refreshVoucher() async {
    if (!voucherStale || _requoting || locked) return;
    final code = quote!.code;
    if (menu.cart.isEmpty) {
      _forgetVoucher(keepCode: true);
      _notify();
      return;
    }
    _requoting = true;
    try {
      final result = await operations.quoteVoucher(
        code: code,
        amount: menu.totalPrice,
        branchId: branchId,
        customerId: lookup == CustomerLookup.member ? member?.userId : null,
      );
      if (voucherState == VoucherState.applied && quote?.code == code) {
        quote = result;
      }
    } on SessionExpiredException {
      // Forgotten, so the stale amount is not asked again in a loop.
      _forgetVoucher(keepCode: true);
      onExpired?.call();
    } on MainBackendException catch (e) {
      if (voucherState == VoucherState.applied && quote?.code == code) {
        voucherState = VoucherState.rejected;
        quote = null;
        voucherMessage =
            'Mã $code không còn dùng được cho giỏ hàng này. ${_voucherReason(e)}';
      }
    } on Exception {
      if (voucherState == VoucherState.applied && quote?.code == code) {
        voucherState = VoucherState.rejected;
        quote = null;
        voucherMessage = 'Chưa kiểm tra lại được mã $code sau khi giỏ đổi.';
      }
    } finally {
      _requoting = false;
      _notify();
    }
  }

  void clearCart() {
    if (locked) return;
    menu.clearCart();
    _identity.clear();
    _pendingItems = null;
    problem = null;
    _notify();
  }

  void setGuests(int value) {
    if (locked) return;
    guests = value.clamp(1, 99);
    _notify();
  }

  void setShowCart(bool value) {
    if (showCart == value) return;
    showCart = value;
    _notify();
  }

  void dismissMessages() {
    notice = null;
    problem = null;
    _notify();
  }

  String get _scope =>
      'main:${operations.identity.user?.id}:$branchId:${takeaway ? (counter ? 'COUNTER' : 'TAKEAWAY') : table?.id}:${sessionId ?? 'NEW'}';

  /// Sends the cart as one order. A second call while one is running does nothing.
  Future<bool> submit() async {
    if (!canSend) return false;
    final items = List<CartItem>.of(menu.cart);
    _identity.forCart(
      scope: _scope,
      guests: takeaway ? 1 : guests,
      customerName: takeaway ? customerName.trim() : '',
      customer: takeaway
          ? '$phoneDigits|$customerEmail|${_linkedMember ?? ''}|$_promotion'
          : '',
      items: items,
    );
    _pendingItems = items;
    return _send();
  }

  /// Sends exactly the request that got no answer (same key, same lines, same table and session).
  Future<bool> retry() async {
    if (uncertain == null || submitting || _pendingItems == null) return false;
    return _send();
  }

  String? get _linkedMember =>
      lookup == CustomerLookup.member ? member?.userId : null;
  String? get _promotion =>
      voucherState == VoucherState.applied ? quote?.code : null;

  /// The body of the order exactly as it is sent (without the table's QR token, which is read again from the floor plan when needed).
  Map<String, dynamic> _bodyFor(
    MainDiningTable? t,
    List<CartItem> items,
    int guestCount,
  ) => {
    'branchId': branchId,
    'type': t == null ? 'Takeaway' : 'DineIn',
    if (t != null) ...{'tableId': t.id, 'tableNumber': t.code},
    if (t != null) 'expectedSessionId': ?sessionId,
    if (t == null) ...{
      // A takeaway order with neither name nor phone has no note; a counter order always says it is one.
      'note': ?takeawayNote(
        counter: counter,
        name: customerName.trim(),
        phone: phoneDigits,
        email: customerEmail,
      ),
      // The member the phone belongs to, and a voucher the Backend accepted for this cart.
      'customerId': ?_linkedMember,
      'promotionCode': ?_promotion,
    } else
      'note': 'Số khách thông báo: $guestCount',
    'items': [
      for (final item in items)
        {
          'productId': item.product.id,
          'quantity': item.quantity,
          'note': item.note.trim(),
          'optionIds': item.selectedOptionIds,
        },
    ],
  };

  Future<bool> _send() async {
    final t = takeaway ? null : table;
    final items = _pendingItems;
    final requestId = _identity.id;
    final actor = operations.identity.user?.id;
    if ((t == null && !takeaway) ||
        items == null ||
        requestId == null ||
        actor == null) {
      return false;
    }
    submitting = true;
    notice = null;
    problem = null;
    _notify();
    try {
      final body = _bodyFor(t, items, guests);
      // Write-ahead: an order that cannot be written down is not sent.
      await journal.add(
        PendingCommand(
          kind: PendingKind.order,
          actorId: actor,
          branchId: branchId,
          subjectId: t?.id ?? _takeawaySubject,
          label:
              '${t == null ? '${counter ? 'Đơn tại quầy' : 'Đơn mang về'} ${customerName.trim()}'.trimRight() : 'Gọi món bàn ${t.code}'}: ${items.fold<int>(0, (s, i) => s + i.quantity)} món, ${formatVnd(items.fold<int>(0, (s, i) => s + i.totalPrice))}',
          path: '/api/v1/orders/',
          key: requestId,
          body: body,
        ),
      );
      return await _post(t, requestId, body, items.length);
    } on JournalWriteException catch (e) {
      problem = e.toString();
      return false;
    } finally {
      submitting = false;
      _notify();
    }
  }

  /// One POST of an order that is already journaled. The journal entry goes only on a definite answer.
  Future<bool> _post(
    MainDiningTable? t,
    String requestId,
    Map<String, dynamic> body,
    int lines, {
    bool clearCart = true,
  }) async {
    try {
      final order = await operations.createOrder(
        branchId: branchId,
        requestId: requestId,
        table: t,
        expectedSessionId: body['expectedSessionId'] as String?,
        note: body['note'] as String?,
        customerId: body['customerId'] as String?,
        promotionCode: body['promotionCode'] as String?,
        items: [
          for (final item in body['items'] as List)
            Map<String, dynamic>.from(item as Map),
        ],
      );
      await journal.remove(requestId);
      if (clearCart) {
        menu.clearCart();
        _identity.clear();
        _pendingItems = null;
        if (t == null) {
          customerName = '';
          customerPhone = '';
          lookup = CustomerLookup.none;
          member = null;
          _forgetVoucher(keepCode: false);
        }
      }
      uncertain = null;
      notice = t == null
          ? 'Đã tạo đơn ${counter ? 'tại quầy' : 'mang về'} ${order.code}. Thu tiền ở mục Đơn hàng thì phiếu mới xuống Bar; giao món cũng ở đó.'
          : 'Đã gửi đơn ${order.code} của bàn ${t.code} xuống quầy pha chế. Xem tiến độ ở màn Pha chế hoặc chi tiết bàn.';
      onOrdered?.call();
      return true;
    } on SessionExpiredException {
      // The sign-in ended: whether the order exists is unknown, so the journal entry stays.
      onExpired?.call();
      return false;
    } on MainBackendException catch (e) {
      final code = e.statusCode;
      final definite = code != null && code < 500 && code != 408 && code != 429;
      if (definite) {
        await journal.remove(requestId);
        _pendingItems = null;
        uncertain = null;
        problem = code == 409 && e.errorCode != 'billing.session_frozen'
            ? 'Bàn hoặc phiên bàn đã thay đổi (có thể người khác vừa gọi món). Kiểm tra bàn rồi gọi lại. Giỏ hàng được giữ.'
            : e.message;
      } else {
        uncertain = _uncertainText;
      }
      return false;
    } on AuthenticationException catch (e) {
      // Refused before anything was sent (role, password change, table not open for orders).
      await journal.remove(requestId);
      _pendingItems = null;
      uncertain = null;
      problem = e.message;
      return false;
    } catch (_) {
      uncertain = _uncertainText;
      return false;
    }
  }

  /// Sends an order found in the journal after a restart, verbatim (same key, lines, table and session). The cart is not touched.
  Future<bool> resendRecovered(PendingCommand entry, MainDiningTable? t) async {
    if (submitting || entry.kind != PendingKind.order) return false;
    submitting = true;
    notice = null;
    problem = null;
    _notify();
    try {
      return await _post(
        t,
        entry.key,
        entry.body,
        (entry.body['items'] as List).length,
        clearCart: false,
      );
    } finally {
      submitting = false;
      _notify();
    }
  }

  static const _uncertainText =
      'Chưa nhận được phản hồi từ hệ thống nên chưa biết đơn đã được lưu hay chưa. Giỏ hàng bị khóa. Gửi lại đúng đơn cũ (không tạo đơn trùng), hoặc kiểm tra bill của bàn.';

  /// The cashier looked at the table's bill and saw no new order: the lock is lifted and the request forgotten, so the same lines can be
  /// sent as a new order. Without that check this could create a second order.
  Future<void> releaseUncertain() async {
    if (uncertain == null || submitting) return;
    final id = _identity.id;
    uncertain = null;
    _pendingItems = null;
    _identity.clear();
    if (id != null) await journal.remove(id);
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _lookupTimer?.cancel();
    menu.dispose();
    super.dispose();
  }
}
