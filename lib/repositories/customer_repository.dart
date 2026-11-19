import '../models/customer_loyalty.dart';
import '../models/customer_models.dart';
import '../models/customer_order.dart';
import '../models/order_creation_models.dart';
import 'product_catalog_repository.dart';

/// Everything the guest and member screens need. Each method names the Backend endpoint the web app already uses, so the
/// Backend adapter (to be written next to `MainOperationsRepository`) only maps responses to these models.
/// `DemoCustomerRepository` answers from memory until then.
abstract interface class CustomerRepository {
  // ---------------------------------------------------------------- account (Identity)
  /// `POST /api/v1/identity/auth/login { login, password }`; refused unless the role is Customer.
  Future<CustomerAccount> signIn(String login, String password);

  /// `POST /api/v1/identity/auth/register { fullName, email, password, confirmPassword }`; signs the member in.
  Future<CustomerAccount> register({
    required String fullName,
    required String email,
    required String password,
  });

  /// `POST /api/v1/identity/auth/forgot-password { email }`; a 6-digit code is mailed.
  Future<void> requestPasswordReset(String email);

  /// `POST /api/v1/identity/auth/reset-password { email, code, newPassword, confirmPassword }`.
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  /// `PUT /api/v1/identity/auth/me` (name, phone) and the taste note of `/api/v1/customers/me`.
  Future<CustomerAccount> updateProfile(CustomerAccount account);

  /// `POST /api/v1/customers/me/erase { password }`: anonymises the member and signs out.
  Future<void> eraseMyData(String password);

  // ---------------------------------------------------------------- brands and branches
  /// `GET /api/v1/identity/public/brands`.
  Future<List<CustomerBrand>> brands();

  /// `POST /api/v1/identity/auth/select-brand { refreshToken, tenantCode }`: the token is then scoped to the brand.
  Future<void> selectBrand(CustomerBrand brand);

  /// `GET /api/v1/identity/branches/active?tenantCode=`.
  Future<List<CustomerBranch>> branches(String brandCode);

  // ---------------------------------------------------------------- menu
  /// `GET /api/v1/menu/public/branches/{branchId}/menu` (same shape as the staff menu read by `MainProductCatalogRepository`).
  Future<ProductCatalogData> menu(String branchId);

  /// `GET /api/v1/orders/recommendations?branchId=&limit=12`.
  Future<List<BestSeller>> bestSellers(String branchId);

  // ---------------------------------------------------------------- table QR (guest and member)
  /// `POST /api/v1/orders/qr/scan { qrToken }`; later calls send `X-Table-Session: sessionToken`.
  Future<TableSession> scanTable(String qrToken);

  /// Demo only: the tables a tester can pretend to scan.
  List<String> get demoTableCodes;

  /// `POST /api/v1/orders/qr/cart/items` for each line, then `POST /api/v1/orders/qr/checkout { promotionCode }`.
  /// The order waits for payment before the bar sees it.
  Future<CustomerOrder> placeTableOrder(
    TableSession table,
    List<CartItem> cart, {
    String? voucherCode,
  });

  /// `GET /api/v1/orders/qr/orders` (the orders of the table session).
  Future<List<CustomerOrder>> tableOrders(TableSession table);

  /// `POST /api/v1/orders/qr/session/bill-request { method: "Cash" | "Transfer" }`: the cashier comes to the table.
  Future<void> callStaff(TableSession table, {required bool cash});

  // ---------------------------------------------------------------- takeaway (member only)
  /// `GET /api/v1/orders/pickup-slots/available?branchId=&date=`.
  Future<List<PickupSlot>> pickupSlots(String branchId, DateTime day);

  /// `POST /api/v1/orders/pickup { branchId, slotStartUtc, promotionCode, items }`; paid online right away.
  Future<CustomerOrder> placeTakeaway(
    CustomerBranch branch,
    PickupSlot slot,
    List<CartItem> cart, {
    String? voucherCode,
  });

  // ---------------------------------------------------------------- payment
  /// `GET /api/v1/payments/merchant-settings/available?branchId=`.
  Future<List<CustomerPayMethod>> payMethods(String branchId);

  /// `POST /api/v1/payments/transactions { orderId, amount, providerCode, branchId }`. A hosted gateway (payOS, MoMo, ZaloPay)
  /// answers a checkout URL; the app opens it, then polls `POST /api/v1/payments/transactions/{id}/query`.
  /// The demo resolves to [succeed] at once and hands back a simulated bill.
  Future<PaymentReceipt> pay(
    CustomerOrder order,
    CustomerPayMethod method, {
    required bool succeed,
  });

  // ---------------------------------------------------------------- my orders (member)
  /// `GET /api/v1/orders/mine`.
  Future<List<CustomerOrder>> myOrders();

  /// `POST /api/v1/orders/{id}/cancel { reason, bankName, bankAccountNumber, bankAccountHolder }` (bank fields when paid).
  Future<CustomerOrder> cancel(CustomerOrder order, CancelRequest request);

  /// `POST /api/v1/customers/feedback { orderId, rating, comment }`.
  Future<void> rate(CustomerOrder order, int stars, String comment);

  // ---------------------------------------------------------------- vouchers and points (member)
  /// `POST /api/v1/customers/vouchers/validate { code, orderAmount, branchId }` → the discount, or an error message.
  Future<int> validateVoucher(String code, int orderAmount);

  /// `GET /api/v1/customers/me/loyalty`.
  Future<LoyaltySummary> loyalty();

  /// `GET /api/v1/customers/me/vouchers?status=Active`.
  Future<List<CustomerVoucher>> myVouchers();

  /// `POST /api/v1/customers/me/redemptions { points }`.
  Future<CustomerVoucher> redeem();

  /// `GET /api/v1/customers/vouchers/hunt` and `POST /api/v1/customers/vouchers/hunt/{id}/claim`.
  Future<List<HuntVoucher>> hunts();
  Future<CustomerVoucher> claimHunt(HuntVoucher hunt);

  // ---------------------------------------------------------------- notifications
  /// `GET /api/v1/customers/me/notifications`, `POST .../read-all`.
  Future<List<CustomerNotification>> notifications();
  Future<void> markAllRead();
}

/// A refusal to show as is (wrong password, empty cart, voucher not valid...).
class CustomerException implements Exception {
  const CustomerException(this.message);

  final String message;

  @override
  String toString() => message;
}
