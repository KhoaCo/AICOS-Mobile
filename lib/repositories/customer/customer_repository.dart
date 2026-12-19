import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../models/customer/indoor_map_models.dart';
import '../product_catalog_repository.dart';

/// Events pushed to the Guest/Customer app. Every event carries a stable [id]; consumers must ignore repeats and
/// never move a status backwards.
sealed class CustomerEvent {
  const CustomerEvent(this.id);
  final String id;
}

class OrderChangedEvent extends CustomerEvent {
  const OrderChangedEvent(super.id, this.order);
  final GuestOrder order;
}

class SessionChangedEvent extends CustomerEvent {
  const SessionChangedEvent(super.id, this.session);
  final TableSession session;
}

class PaymentChangedEvent extends CustomerEvent {
  const PaymentChangedEvent(super.id, this.bill);
  final SessionBill bill;
}

/// The member's server session ended (the refresh token was refused): the app signs the member out. Table session and cart are untouched.
class AccountExpiredEvent extends CustomerEvent {
  const AccountExpiredEvent(super.id);
}

class NotificationEvent extends CustomerEvent {
  const NotificationEvent(super.id, this.notification);
  final CustomerNotification notification;
}

/// What a repository can really do. The UI shows "chưa khả dụng" for the sections that are off instead of faking them.
class CustomerCapabilities {
  const CustomerCapabilities({
    this.browse = false,
    this.featured = false,
    this.scan = false,
    this.cart = false,
    this.orders = false,
    this.notifications = false,
    this.login = false,
    this.map = false,
    this.sharedCart = false,
  });

  /// Everything on: Demo Mode.
  const CustomerCapabilities.all()
    : browse = true,
      featured = true,
      scan = true,
      cart = true,
      orders = true,
      notifications = true,
      login = true,
      map = true,
      sharedCart = false;

  /// Ordering at the table with the real Backend (R2/R3) and the member account (R5): browse, scan the table QR, the shared cart of the table,
  /// the orders/bill of the session, and sign-in with profile, history and vouchers. Featured items stay off.
  const CustomerCapabilities.tableOrdering()
    : browse = true,
      featured = false,
      scan = true,
      cart = true,
      orders = true,
      notifications = true,
      login = true,
      map = true,
      sharedCart = true;

  /// Public branches + menu only (R1 against the real Backend); the map of a branch is public too (R7), so a branch without one says so.
  const CustomerCapabilities.browseOnly()
    : browse = true,
      featured = false,
      scan = false,
      cart = false,
      orders = false,
      notifications = false,
      login = false,
      map = true,
      sharedCart = false;

  final bool browse, featured, scan, cart, orders, notifications, login, map;

  /// The cart lives on the server and belongs to the table (Backend), instead of being a private list on this phone (Demo).
  final bool sharedCart;
}

/// Client contract for the Guest/Customer app. The Demo implementation is local fixtures only; the Main API
/// adapter is attached only after the Backend contract is verified (see docs/GUEST_CUSTOMER_BACKEND_MAPPING.md).
abstract interface class CustomerRepository {
  bool get isDemo;
  CustomerCapabilities get capabilities;

  /// Asks the server what it can do right now, so ordering is only offered when every guarantee it needs exists. Never throws:
  /// when the server cannot be asked, the capabilities stay as they were.
  Future<void> refreshCapabilities();

  /// True once the server's answer about its capabilities has been read this session (a "no such endpoint" answer counts). Until then
  /// [capabilities] is only the safe default, so the app asks again instead of leaving ordering off until the app is restarted.
  bool get capabilitiesKnown;

  Stream<CustomerEvent> get events;

  /// How the orders of the table are followed right now (see [LiveStatus]); the screen shows it so the guest knows whether it updates itself.
  ValueListenable<LiveStatus> get liveStatus;

  /// Starts following the table session [sessionId] (the server tells the app when its orders change; the app reads them through REST),
  /// or stops following when it is null. Changes arrive as [events]. Safe to call again with the same id.
  void watchSession(String? sessionId);

  Future<List<CustomerBranch>> branches();
  Future<List<PromoBanner>> banners();

  /// Menu of [branchId]. Demo ignores it (one fixture menu); the real Backend needs it.
  Future<ProductCatalogData> catalog({String? branchId});

  /// Product ids the branch sold most in the last 30 days, best first. Empty when nothing was sold yet.
  Future<List<String>> bestSellers({String? branchId});
  Future<IndoorLayout?> indoorLayout(String branchId);

  Future<QrScanResult> resolveQr(String code);
  Future<TableSession> refreshSession(String sessionId);

  /// Idempotent per [operationKey]: replaying the same key returns the same order and never creates a second one.
  /// With a shared cart the server takes the cart itself: [lines] only describe what the guest saw, and [cartVersion] says which cart it was.
  Future<GuestOrder> submitOrder({
    required TableSession session,
    required String operationKey,
    required List<GuestOrderLine> lines,
    String note = '',
    String? cartVersion,
    String? promotionCode,
  });
  Future<GuestOrder?> findOrderByKey(String sessionId, String operationKey);

  /// The cart of the table (shared cart only). Setting an absolute quantity is safe to repeat; adding is not offered on purpose.
  Future<SharedCart> sharedCart(String sessionId);
  Future<SharedCart> upsertSharedCartLine({
    required String sessionId,
    required String productId,
    required int quantity,
    String note = '',
    List<String> optionIds = const [],
  });
  Future<SharedCart> setSharedCartQuantity({
    required String sessionId,
    required String lineId,
    required int quantity,
  });
  Future<SessionBill> bill(String sessionId);
  Future<SessionBill> requestPayment({
    required String sessionId,
    required PaymentMethod method,
    required String operationKey,
  });
  Future<SessionBill> cancelPayment(String sessionId);

  Future<List<CustomerNotification>> notifications();

  /// Marks a notification of the signed-in member read on the server. Throws [CustomerApiException] when the server refuses.
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead();
  Future<CustomerIdentity> login(String email, String password);

  /// Ends the member's server session and forgets every token. Never throws: the app is signed out either way.
  Future<void> logout();

  /// Reads tier and points again (the Backend creates a new member's loyalty profile a moment after sign-in). Returns [current] when the
  /// customer service still does not answer.
  Future<CustomerIdentity> refreshIdentity(CustomerIdentity current);

  /// Saves the editable profile fields and returns the identity as the server now holds it ([current] when nothing could change it).
  Future<CustomerIdentity> updateProfile(
    CustomerIdentity current, {
    String? name,
    String? phone,
    DateTime? birthday,
  });
  Future<List<CustomerVoucher>> vouchers(String customerId);
  Future<List<CustomerPastOrder>> history(String customerId);

  /// The member's orders that are still being made, whoever placed them (counter, take-away, pre-order or table).
  Future<List<CustomerLiveOrder>> liveOrders(String customerId);
  Future<List<String>> suggestedProductIds(String customerId);
}

/// Used in Main-API mode until the Backend contract exists: every call fails honestly, nothing is faked.
class UnavailableCustomerRepository implements CustomerRepository {
  const UnavailableCustomerRepository();

  static const message =
      'Tính năng khách hàng chưa kết nối Backend thật nên chưa khả dụng.';
  Never _unavailable() => throw const CustomerApiException(message);

  @override
  bool get isDemo => false;
  @override
  CustomerCapabilities get capabilities => const CustomerCapabilities();
  @override
  Future<void> refreshCapabilities() async {}
  @override
  bool get capabilitiesKnown => true;
  static final _off = ValueNotifier<LiveStatus>(LiveStatus.off);
  @override
  ValueListenable<LiveStatus> get liveStatus => _off;
  @override
  void watchSession(String? sessionId) {}
  @override
  Stream<CustomerEvent> get events => const Stream.empty();
  @override
  Future<List<CustomerBranch>> branches() async => _unavailable();
  @override
  Future<List<PromoBanner>> banners() async => _unavailable();
  @override
  Future<ProductCatalogData> catalog({String? branchId}) async =>
      _unavailable();
  @override
  Future<List<String>> bestSellers({String? branchId}) async => const [];
  @override
  Future<IndoorLayout?> indoorLayout(String branchId) async => _unavailable();
  @override
  Future<QrScanResult> resolveQr(String code) async => _unavailable();
  @override
  Future<TableSession> refreshSession(String sessionId) async => _unavailable();
  @override
  Future<GuestOrder> submitOrder({
    required TableSession session,
    required String operationKey,
    required List<GuestOrderLine> lines,
    String note = '',
    String? cartVersion,
    String? promotionCode,
  }) async => _unavailable();
  @override
  Future<GuestOrder?> findOrderByKey(String s, String k) async =>
      _unavailable();
  @override
  Future<SharedCart> sharedCart(String sessionId) async => _unavailable();
  @override
  Future<SharedCart> upsertSharedCartLine({
    required String sessionId,
    required String productId,
    required int quantity,
    String note = '',
    List<String> optionIds = const [],
  }) async => _unavailable();
  @override
  Future<SharedCart> setSharedCartQuantity({
    required String sessionId,
    required String lineId,
    required int quantity,
  }) async => _unavailable();
  @override
  Future<SessionBill> bill(String sessionId) async => _unavailable();
  @override
  Future<SessionBill> requestPayment({
    required String sessionId,
    required PaymentMethod method,
    required String operationKey,
  }) async => _unavailable();
  @override
  Future<SessionBill> cancelPayment(String sessionId) async => _unavailable();
  @override
  Future<List<CustomerNotification>> notifications() async => _unavailable();
  @override
  Future<void> markNotificationRead(String id) async => _unavailable();
  @override
  Future<void> markAllNotificationsRead() async => _unavailable();
  @override
  Future<CustomerIdentity> login(String email, String password) async =>
      _unavailable();
  @override
  Future<void> logout() async {}
  @override
  Future<CustomerIdentity> refreshIdentity(CustomerIdentity current) async =>
      current;
  @override
  Future<CustomerIdentity> updateProfile(
    CustomerIdentity current, {
    String? name,
    String? phone,
    DateTime? birthday,
  }) async => _unavailable();
  @override
  Future<List<CustomerVoucher>> vouchers(String customerId) async =>
      _unavailable();
  @override
  Future<List<CustomerPastOrder>> history(String customerId) async =>
      _unavailable();
  @override
  Future<List<CustomerLiveOrder>> liveOrders(String customerId) async =>
      _unavailable();
  @override
  Future<List<String>> suggestedProductIds(String customerId) async =>
      _unavailable();
}
