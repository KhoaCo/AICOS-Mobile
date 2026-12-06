/// Main API is the default; AICOS_MAIN_API=false enables Demo Mode.
abstract final class MainBackendConfig {
  static const tenantCode = String.fromEnvironment(
    'AICOS_MAIN_TENANT_CODE',
    defaultValue: 'caphenha',
  );
  static const enabled = bool.fromEnvironment(
    'AICOS_MAIN_API',
    defaultValue: true,
  );
  static const baseUrl = String.fromEnvironment(
    'AICOS_MAIN_BASE_URL',
    defaultValue: 'https://gateway-production-1cc8bc43.up.railway.app',
  );

  /// Pre-order (pickup): placing and paying real orders. Off by default: it is only turned on for an environment where the Backend gaps of
  /// docs/CUSTOMER_PICKUP_API_MAPPING.md are closed and the payment provider is verified. Reading slots and orders needs no flag.
  static const pickupOrdering = bool.fromEnvironment('AICOS_PICKUP_ORDERING');

  /// The provider code sent to `POST /payments/transactions` for a pickup order (Mock, VietQR, Momo, ZaloPay, PayOS).
  static const pickupProvider = String.fromEnvironment(
    'AICOS_PICKUP_PROVIDER',
    defaultValue: 'PayOS',
  );

  /// Money collection and cashier shifts on the Windows app (cash on a table bill, open/close shift). Off by default: it is turned on only
  /// for a Windows build whose recovery (lost answers, restarts) has been proven against a real run.
  static const desktopPayments = bool.fromEnvironment('AICOS_DESKTOP_PAYMENTS');

  static Uri get endpoint {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw const FormatException('Cần cấu hình URL gốc của API Gateway.');
    }
    return uri;
  }
}
