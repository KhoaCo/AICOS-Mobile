import '../config/main_backend_config.dart';

/// What the Settings screen says about this build and the server it talks to. Only facts that are known without asking the Backend; a
/// secret (token, password, key) is never part of it.
class DesktopSettingsInfo {
  const DesktopSettingsInfo({
    required this.version,
    required this.server,
    required this.tenantCode,
  });

  /// Reads the build's own configuration.
  factory DesktopSettingsInfo.fromBuild() => DesktopSettingsInfo(
    version: appVersion,
    server: serverLabel(() => MainBackendConfig.endpoint),
    tenantCode: MainBackendConfig.tenantCode,
  );

  /// Must equal `version:` of pubspec.yaml (a test compares them), because the app has no package-info plugin to ask.
  static const appVersion = '1.0.0+1';

  final String version;

  /// Scheme and host (and port) of the API gateway, or a sentence saying it is not configured.
  final String server;
  final String tenantCode;

  /// The gateway as "scheme://host:port". A malformed configuration is reported, never guessed at.
  static String serverLabel(Uri Function() endpoint) {
    try {
      final uri = endpoint();
      return '${uri.scheme}://${uri.authority}';
    } on FormatException {
      return 'Chưa cấu hình URL API Gateway';
    }
  }
}
