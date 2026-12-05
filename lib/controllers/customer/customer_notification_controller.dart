import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_repository.dart';
import 'customer_context_controller.dart';
import 'customer_order_controller.dart';

enum NotificationFilter { all, order, promo }

enum NotificationTargetKind { order, promo, expired, history }

class NotificationTarget {
  const NotificationTarget(this.kind, {this.order, this.reason});
  final NotificationTargetKind kind;
  final GuestOrder? order;
  final String? reason;
}

/// Notifications are shown only for the current table session (order events) and the signed-in customer (personal
/// promos). Public promos are visible to everyone. Repeated or older events never duplicate or un-read anything.
///
/// With the real Backend there are two sources and they are never shown together: a guest sees the notifications this phone made from the
/// order changes it saw (kept in memory only), a signed-in member sees the inbox of the server (read state and unread count are the server's).
class CustomerNotificationController extends ChangeNotifier {
  CustomerNotificationController(
    this._repository,
    this._context,
    this._orders,
  ) {
    _context.addListener(_onContextChanged);
  }

  final CustomerRepository _repository;
  final CustomerContextController _context;
  final CustomerOrderController _orders;

  final Map<String, CustomerNotification> _byId = {};
  final _seenEvents = <String>{};
  LoadStatus status = LoadStatus.idle;
  String? error;

  /// A refused "read" / "read all" (shown once, cleared by the next success).
  String? actionError;
  NotificationFilter filter = NotificationFilter.all;
  String? _memberFor;
  var _disposed = false;

  /// The member's inbox comes from the server (the real Backend); everything else (Demo, a guest) lives on this phone.
  bool get _serverInbox => !_repository.isDemo && _context.identity != null;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _onContextChanged() {
    final id = _context.identity?.id;
    if (!_repository.isDemo && id != _memberFor) {
      _memberFor = id;
      // Whoever was signed in before takes their inbox with them; the next member (or a guest) never sees it.
      _byId.removeWhere((_, n) => n.customerId != null);
      if (id != null) unawaited(load());
    }
    _notify();
  }

  /// The member's inbox brought something new (a payment, an order ready): the hub reads the points again, which may have changed.
  void Function()? onNewServerItems;

  Future<void> load() async {
    status = LoadStatus.loading;
    error = null;
    _notify();
    try {
      _store(await _repository.notifications());
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      status = LoadStatus.error;
      error = e.message;
    }
    _notify();
  }

  /// Reads the member's inbox again without a spinner (opening the tab, coming back to the app, an order changed). A failed read keeps what
  /// is shown.
  Future<void> refresh() async {
    if (!_serverInbox) return;
    final id = _context.identity?.id;
    try {
      final fresh = await _repository.notifications();
      if (_disposed || _context.identity?.id != id) return;
      final news = fresh.any((n) => !_byId.containsKey(n.id));
      _store(fresh);
      if (news) onNewServerItems?.call();
      status = LoadStatus.ready;
      _notify();
    } on CustomerApiException {
      // Keep the inbox on screen; the next trigger tries again.
    }
  }

  void _store(List<CustomerNotification> items) {
    if (_serverInbox) {
      // The server is the truth for a member: replace what this phone held (read state included).
      _byId.removeWhere((_, n) => n.customerId != null);
      for (final item in items) {
        _byId[item.id] = item;
      }
    } else {
      for (final item in items) {
        _byId.putIfAbsent(item.id, () => item);
      }
    }
  }

  bool _visible(CustomerNotification n) {
    // A signed-in member sees only the server inbox: the notifications made on this phone for a guest are hidden, never doubled.
    if (_serverInbox) return n.customerId == _context.identity?.id;
    // The table this phone left once it was paid keeps its notifications (payment recorded, order served).
    return (n.sessionId == null ||
            n.sessionId == _context.session?.id ||
            _orders.finishedSessions.contains(n.sessionId)) &&
        (n.customerId == null || n.customerId == _context.identity?.id);
  }

  List<CustomerNotification> get visible =>
      _byId.values.where(_visible).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  List<CustomerNotification> get items => [
    for (final n in visible)
      if (filter == NotificationFilter.all ||
          (filter == NotificationFilter.order &&
              n.kind == CustomerNotificationKind.order) ||
          (filter == NotificationFilter.promo &&
              n.kind == CustomerNotificationKind.promo))
        n,
  ];

  int get unreadCount => visible.where((n) => !n.isRead).length;

  void setFilter(NotificationFilter next) {
    filter = next;
    notifyListeners();
  }

  /// Marks one notification read. A member's goes to the server too: shown read at once, and put back if the server refuses.
  Future<void> markRead(String id) async {
    final n = _byId[id];
    if (n == null || n.isRead) return;
    _byId[id] = n.copyWith(isRead: true);
    _notify();
    if (!_serverInbox || n.customerId == null) return;
    try {
      await _repository.markNotificationRead(id);
      actionError = null;
    } on CustomerApiException catch (e) {
      if (_byId[id] != null) _byId[id] = n;
      actionError = e.message;
      _notify();
    }
  }

  Future<void> markAllRead() async {
    final before = {
      for (final n in visible)
        if (!n.isRead) n.id: n,
    };
    for (final n in before.values) {
      _byId[n.id] = n.copyWith(isRead: true);
    }
    _notify();
    if (!_serverInbox || before.isEmpty) return;
    try {
      await _repository.markAllNotificationsRead();
      actionError = null;
    } on CustomerApiException catch (e) {
      // The server refused: the member must not believe everything was read.
      before.forEach((id, n) {
        if (_byId[id] != null) _byId[id] = n;
      });
      actionError = e.message;
      _notify();
    }
  }

  void onEvent(CustomerEvent event) {
    // An order of a signed-in member changed: the server writes the notification a moment after the change, so read the inbox again.
    if (_serverInbox &&
        (event is OrderChangedEvent || event is PaymentChangedEvent)) {
      unawaited(refresh());
      return;
    }
    if (event is! NotificationEvent || !_seenEvents.add(event.id)) return;
    // The same notification id is stored once; a replay never resets its read state.
    _byId.putIfAbsent(event.notification.id, () => event.notification);
    _notify();
  }

  /// Resolves where a notification leads. Anything that no longer exists in the current session is `expired`,
  /// shown as a safe screen instead of a broken page.
  NotificationTarget resolve(CustomerNotification n) {
    if (n.kind == CustomerNotificationKind.promo) {
      return const NotificationTarget(NotificationTargetKind.promo);
    }
    if (n.sessionId == null && n.customerId != null) {
      // A member's notification belongs to the account, not to a table: it opens the order while that order is in the table now, and the
      // purchase history once the table is paid and closed.
      final order = n.orderId == null ? null : _orders.orderById(n.orderId!);
      return order == null
          ? const NotificationTarget(NotificationTargetKind.history)
          : NotificationTarget(NotificationTargetKind.order, order: order);
    }
    final session = _context.session;
    if (n.sessionId != null &&
        _orders.finishedSessions.contains(n.sessionId) &&
        session?.id != n.sessionId) {
      // The paid table this phone left: its orders are under "Lịch sử", the table itself is over.
      return const NotificationTarget(
        NotificationTargetKind.expired,
        reason: 'Phiên bàn đã đóng. Đơn đã thanh toán nằm ở mục Lịch sử.',
      );
    }
    if (session == null || session.id != n.sessionId) {
      return const NotificationTarget(
        NotificationTargetKind.expired,
        reason: 'Thông báo này thuộc một phiên bàn khác.',
      );
    }
    if (session.status == TableSessionStatus.closed) {
      return const NotificationTarget(
        NotificationTargetKind.expired,
        reason: 'Phiên bàn đã đóng nên không còn xem được chi tiết.',
      );
    }
    final orderId = n.orderId;
    if (orderId == null) {
      return const NotificationTarget(NotificationTargetKind.promo);
    }
    final order = _orders.orderById(orderId);
    return order == null
        ? const NotificationTarget(
            NotificationTargetKind.expired,
            reason: 'Không tìm thấy đơn hàng này.',
          )
        : NotificationTarget(NotificationTargetKind.order, order: order);
  }

  @override
  void dispose() {
    _disposed = true;
    _context.removeListener(_onContextChanged);
    super.dispose();
  }
}
