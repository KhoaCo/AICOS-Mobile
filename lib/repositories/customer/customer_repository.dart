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

/// Client contract for the Guest/Customer app. The Demo implementation is local fixtures only; the Main API
/// adapter is attached only after the Backend contract is verified (see docs/GUEST_CUSTOMER_BACKEND_MAPPING.md).
abstract interface class CustomerRepository {
  bool get isDemo;

  Stream<CustomerEvent> get events;

  Future<List<CustomerBranch>> branches();
  Future<List<PromoBanner>> banners();
  Future<ProductCatalogData> catalog();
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
  Stream<CustomerEvent> get events => const Stream.empty();
  @override
  Future<List<CustomerBranch>> branches() async => _unavailable();
  @override
  Future<List<PromoBanner>> banners() async => _unavailable();
  @override
  Future<ProductCatalogData> catalog() async => _unavailable();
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
