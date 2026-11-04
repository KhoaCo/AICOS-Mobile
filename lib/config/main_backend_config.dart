/// Main API is the default; AICOS_MAIN_API=false enables Demo Mode.
abstract final class MainBackendConfig {
  static const tenantCode = String.fromEnvironment(
    'AICOS_MAIN_TENANT_CODE',
    defaultValue: 'aicos-cashier-local',
  );
  static const enabled = bool.fromEnvironment(
    'AICOS_MAIN_API',
    defaultValue: true,
  );
  static const baseUrl = String.fromEnvironment(
    'AICOS_MAIN_BASE_URL',
    defaultValue: 'http://127.0.0.1:8081',
  );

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
