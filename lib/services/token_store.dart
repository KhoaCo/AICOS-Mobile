import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.accessTokenExpiresAt,
    required this.refreshTokenExpiresAt,
  });

  final String accessToken;
  final String refreshToken;
  final DateTime accessTokenExpiresAt;
  final DateTime refreshTokenExpiresAt;
}

abstract interface class TokenStore {
  Future<void> save(AuthTokens tokens);
  Future<AuthTokens?> read();
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _accessTokenKey = 'aicos.access_token';
  static const _refreshTokenKey = 'aicos.refresh_token';
  static const _accessExpiryKey = 'aicos.access_token_expires_at';
  static const _refreshExpiryKey = 'aicos.refresh_token_expires_at';

  final FlutterSecureStorage _storage;

  @override
  Future<void> save(AuthTokens tokens) async {
    await Future.wait([
      _storage.write(key: _accessTokenKey, value: tokens.accessToken),
      _storage.write(key: _refreshTokenKey, value: tokens.refreshToken),
      _storage.write(
        key: _accessExpiryKey,
        value: tokens.accessTokenExpiresAt.toUtc().toIso8601String(),
      ),
      _storage.write(
        key: _refreshExpiryKey,
        value: tokens.refreshTokenExpiresAt.toUtc().toIso8601String(),
      ),
    ]);
  }

  @override
  Future<AuthTokens?> read() async {
    final values = await Future.wait([
      _storage.read(key: _accessTokenKey),
      _storage.read(key: _refreshTokenKey),
      _storage.read(key: _accessExpiryKey),
      _storage.read(key: _refreshExpiryKey),
    ]);
    if (values.any((value) => value == null)) return null;

    final accessExpiry = DateTime.tryParse(values[2]!);
    final refreshExpiry = DateTime.tryParse(values[3]!);
    if (accessExpiry == null || refreshExpiry == null) {
      await clear();
      return null;
    }

    return AuthTokens(
      accessToken: values[0]!,
      refreshToken: values[1]!,
      accessTokenExpiresAt: accessExpiry,
      refreshTokenExpiresAt: refreshExpiry,
    );
  }

  @override
  Future<void> clear() => _storage.deleteAll();
}
