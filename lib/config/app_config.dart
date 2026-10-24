abstract final class AppConfig {
  static const apiMode = bool.fromEnvironment('AICOS_API_MODE');

  static const apiBaseUrl = String.fromEnvironment(
    'AICOS_API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080',
  );
}
