import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_repository.dart';
import 'customer_context_controller.dart';
import 'customer_order_controller.dart';

enum NotificationFilter { all, order, promo }

enum NotificationTargetKind { order, promo, expired }

class NotificationTarget {
  const NotificationTarget(this.kind, {this.order, this.reason});
  final NotificationTargetKind kind;
  final GuestOrder? order;
  final String? reason;
}

/// Notifications are shown only for the current table session (order events) and the signed-in customer (personal
/// promos). Public promos are visible to everyone. Repeated or older events never duplicate or un-read anything.
class CustomerNotificationController extends ChangeNotifier {
  CustomerNotificationController(
    this._repository,
    this._context,
    this._orders,
  ) {
    _context.addListener(notifyListeners);
  }

  final CustomerRepository _repository;
  final CustomerContextController _context;
  final CustomerOrderController _orders;

  final Map<String, CustomerNotification> _byId = {};
  final _seenEvents = <String>{};
  LoadStatus status = LoadStatus.idle;
  String? error;
  NotificationFilter filter = NotificationFilter.all;

  Future<void> load() async {
    status = LoadStatus.loading;
    error = null;
    notifyListeners();
    try {
      for (final item in await _repository.notifications()) {
        _byId.putIfAbsent(item.id, () => item);
      }
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      status = LoadStatus.error;
      error = e.message;
    }
    notifyListeners();
  }

  bool _visible(CustomerNotification n) =>
      (n.sessionId == null || n.sessionId == _context.session?.id) &&
      (n.customerId == null || n.customerId == _context.identity?.id);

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

  void markRead(String id) {
    final n = _byId[id];
    if (n == null || n.isRead) return;
    _byId[id] = n.copyWith(isRead: true);
    notifyListeners();
  }

  void markAllRead() {
    for (final n in visible) {
      _byId[n.id] = n.copyWith(isRead: true);
    }
    notifyListeners();
  }

  void onEvent(CustomerEvent event) {
    if (event is! NotificationEvent || !_seenEvents.add(event.id)) return;
    // The same notification id is stored once; a replay never resets its read state.
    _byId.putIfAbsent(event.notification.id, () => event.notification);
    notifyListeners();
  }

  /// Resolves where a notification leads. Anything that no longer exists in the current session is `expired`,
  /// shown as a safe screen instead of a broken page.
  NotificationTarget resolve(CustomerNotification n) {
    if (n.kind == CustomerNotificationKind.promo) {
      return const NotificationTarget(NotificationTargetKind.promo);
    }
    final session = _context.session;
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
    _context.removeListener(notifyListeners);
    super.dispose();
  }
}
