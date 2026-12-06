import 'dart:async';

import 'package:flutter/foundation.dart';

import '../controllers/create_order_controller.dart';
import '../controllers/order_request_identity.dart';
import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/order_creation_models.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/product_catalog_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/display_formatters.dart';
import 'desktop_takeaway_controller.dart' show counterNote;
import 'recovery_journal.dart';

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
          ? nameValid && pendingForTakeaway() == null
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
    // A takeaway order with no name has no note; a counter order always says it is one.
    if (t != null || counter || customerName.trim().isNotEmpty)
      'note': t == null
          ? (counter
                ? counterNote(customerName.trim())
                : 'Tên nhận hàng: ${customerName.trim()}')
          : 'Số khách thông báo: $guestCount',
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
        if (t == null) customerName = '';
      }
      uncertain = null;
      notice = t == null
          ? 'Backend đã lưu đơn ${counter ? 'tại quầy' : 'mang về'} ${order.code}. Thu tiền ở mục Đơn hàng thì phiếu mới xuống Bar; giao món cũng ở đó.'
          : 'Backend đã lưu đơn ${order.code} cho bàn ${t.code}. Theo dõi pha chế ở màn Pha chế hoặc chi tiết bàn.';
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
      'Chưa nhận được phản hồi từ Backend nên chưa biết đơn đã được lưu hay chưa. Giỏ hàng bị khóa. Gửi lại đúng đơn cũ (không tạo đơn trùng), hoặc kiểm tra bill của bàn.';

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
    menu.dispose();
    super.dispose();
  }
}
