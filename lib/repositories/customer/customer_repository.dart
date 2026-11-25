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
      map = true;

  /// Public branches + menu only (R1 against the real Backend).
  const CustomerCapabilities.browseOnly()
    : browse = true,
      featured = false,
      scan = false,
      cart = false,
      orders = false,
      notifications = false,
      login = false,
      map = false;

  final bool browse, featured, scan, cart, orders, notifications, login, map;
}

/// Client contract for the Guest/Customer app. The Demo implementation is local fixtures only; the Main API
/// adapter is attached only after the Backend contract is verified (see docs/GUEST_CUSTOMER_BACKEND_MAPPING.md).
abstract interface class CustomerRepository {
  bool get isDemo;
  CustomerCapabilities get capabilities;

  Stream<CustomerEvent> get events;

  Future<List<CustomerBranch>> branches();
  Future<List<PromoBanner>> banners();

  /// Menu of [branchId]. Demo ignores it (one fixture menu); the real Backend needs it.
  Future<ProductCatalogData> catalog({String? branchId});
  Future<IndoorLayout?> indoorLayout(String branchId);

  Future<QrScanResult> resolveQr(String code);
  Future<TableSession> refreshSession(String sessionId);

  /// Idempotent per [operationKey]: replaying the same key returns the same order and never creates a second one.
  Future<GuestOrder> submitOrder({
    required TableSession session,
    required String operationKey,
    required List<GuestOrderLine> lines,
    String note = '',
  });
  Future<GuestOrder?> findOrderByKey(String sessionId, String operationKey);
  Future<SessionBill> bill(String sessionId);
  Future<SessionBill> requestPayment({
    required String sessionId,
    required PaymentMethod method,
    required String operationKey,
  });
  Future<SessionBill> cancelPayment(String sessionId);

  Future<List<CustomerNotification>> notifications();
  Future<CustomerIdentity> login(String email, String password);
  Future<List<CustomerVoucher>> vouchers(String customerId);
  Future<List<CustomerPastOrder>> history(String customerId);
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
  Stream<CustomerEvent> get events => const Stream.empty();
  @override
  Future<List<CustomerBranch>> branches() async => _unavailable();
  @override
  Future<List<PromoBanner>> banners() async => _unavailable();
  @override
  Future<ProductCatalogData> catalog({String? branchId}) async =>
      _unavailable();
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
  }) async => _unavailable();
  @override
  Future<GuestOrder?> findOrderByKey(String s, String k) async =>
      _unavailable();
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
  Future<CustomerIdentity> login(String email, String password) async =>
      _unavailable();
  @override
  Future<List<CustomerVoucher>> vouchers(String customerId) async =>
      _unavailable();
  @override
  Future<List<CustomerPastOrder>> history(String customerId) async =>
      _unavailable();
  @override
  Future<List<String>> suggestedProductIds(String customerId) async =>
      _unavailable();
}
