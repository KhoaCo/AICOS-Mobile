import '../../models/customer/customer_models.dart';
import '../../models/customer/indoor_map_models.dart';
import '../../models/authentication_models.dart';
import '../../services/main_backend_client.dart';
import '../main_branch_menu_parser.dart';
import '../product_catalog_repository.dart';
import 'customer_repository.dart';

/// Guest/Customer repository for the real Backend, **R1: public browse only**.
///
/// It sends exactly two anonymous, read-only requests (no token, no cookie, no session header):
/// - `GET /api/v1/identity/branches/active?tenantCode=…`
/// - `GET /api/v1/menu/public/branches/{branchId}/menu`
///
/// Everything else (QR scan, cart, checkout, orders, bill, payment, notifications, login, map) is deliberately not wired:
/// those methods fail with a clear "not available" error and never return fixture or fake-success data. It uses its own
/// [MainBackendClient], never the Staff credentials.
class MainCustomerRepository implements CustomerRepository {
  MainCustomerRepository(this._client, {required this.tenantCode});

  final MainBackendClient _client;
  final String tenantCode;

  static const notAvailable =
      'Tính năng này chưa khả dụng khi kết nối Backend thật.';
  static const _malformed =
      'Dữ liệu từ máy chủ không đúng định dạng. Vui lòng thử lại sau.';

  @override
  bool get isDemo => false;
  @override
  CustomerCapabilities get capabilities =>
      const CustomerCapabilities.browseOnly();
  @override
  Stream<CustomerEvent> get events => const Stream.empty();

  Never _unavailable() => throw const CustomerApiException(notAvailable);

  // ---- Public browse ------------------------------------------------------------------------------------------

  @override
  Future<List<CustomerBranch>> branches() async {
    final code = tenantCode.trim();
    if (code.isEmpty) {
      throw const CustomerApiException(
        'Chưa cấu hình mã thương hiệu (AICOS_MAIN_TENANT_CODE).',
      );
    }
    final json = await _get(
      '/api/v1/identity/branches/active?tenantCode=${Uri.encodeQueryComponent(code)}',
    );
    try {
      if (json is! List) throw const FormatException();
      final seen = <String>{};
      final result = <CustomerBranch>[];
      for (final item in json) {
        final map = item as Map<String, dynamic>;
        final id = map['id'] as String;
        final name = (map['name'] as String).trim();
        if (id.isEmpty || name.isEmpty) continue;
        // The endpoint lists active branches only; anything else is skipped rather than shown.
        if (map['status'] != 'Active') continue;
        if (!seen.add(id)) throw const FormatException();
        result.add(
          CustomerBranch(
            id: id,
            name: name,
            address: _text(map['address']),
            phone: _text(map['phone']),
            hours: formatHours(map['openingTime'], map['closingTime']),
          ),
        );
      }
      return result;
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  @override
  Future<List<PromoBanner>> banners() async => const [];

  @override
  Future<ProductCatalogData> catalog({String? branchId}) async {
    if (branchId == null || branchId.isEmpty) {
      throw const CustomerApiException('Hãy chọn chi nhánh để xem thực đơn.');
    }
    final json = await _get(
      '/api/v1/menu/public/branches/${Uri.encodeComponent(branchId)}/menu',
    );
    try {
      return parseBranchMenu(json as Map<String, dynamic>, branchId);
    } on FormatException {
      throw const CustomerApiException(_malformed);
    } on TypeError {
      throw const CustomerApiException(_malformed);
    }
  }

  Future<Object?> _get(String path) async {
    try {
      return await _client.requestJson('GET', path);
    } on MainBackendException catch (e) {
      // Public endpoints: the Staff wording about accounts/passwords would be wrong here.
      throw CustomerApiException(switch (e.statusCode) {
        401 || 403 => 'Máy chủ chưa cho phép xem thông tin này.',
        404 =>
          'Không tìm thấy dữ liệu (thương hiệu hoặc chi nhánh không tồn tại).',
        _ => e.message,
      });
    } on AuthenticationException catch (e) {
      throw CustomerApiException(e.message);
    }
  }

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// `07:00:00` + `22:30:00` → `07:00 – 22:30`. A missing side is described honestly, both missing → null.
  static String? formatHours(Object? opening, Object? closing) {
    String? hm(Object? value) {
      if (value is! String) return null;
      final match = RegExp(r'^(\d{2}):(\d{2})').firstMatch(value);
      return match == null ? null : '${match[1]}:${match[2]}';
    }

    final open = hm(opening), close = hm(closing);
    if (open != null && close != null) return '$open – $close';
    if (open != null) return 'Mở cửa từ $open';
    if (close != null) return 'Đóng cửa lúc $close';
    return null;
  }

  // ---- Not wired in R1 ----------------------------------------------------------------------------------------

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
