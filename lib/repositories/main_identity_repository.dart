import '../models/authentication_models.dart';
import '../models/main_identity.dart';
import '../services/main_backend_client.dart';

/// Tokens live in memory only in this first integration stage.
/// No password persistence and no reuse of legacy secure-storage keys.
class MainIdentityRepository {
  MainIdentityRepository(this._client);

  final MainBackendClient _client;
  MainAuthTokens? _tokens;
  Future<void>? _refreshing;
  int _generation = 0;

  MainIdentity? get user => _tokens?.user;

  Future<void> login(String account, String password) async {
    final generation = ++_generation;
    _tokens = null;
    final tokens = _parse(
      await _client.request(
        'POST',
        '/api/v1/identity/auth/login',
        body: {'login': account.trim(), 'password': password},
      ),
    );
    if (generation != _generation) {
      await _revoke(tokens);
      throw const SessionExpiredException();
    }
    if (!tokens.user.isSupportedStaff) {
      await _revoke(tokens);
      throw const AuthenticationException(
        'Tài khoản không có vai trò nhân viên hoặc chi nhánh phù hợp.',
      );
    }
    _tokens = tokens;
  }

  Future<MainIdentity> currentUser() async {
    final user = MainIdentity.fromJson(
      (await request('GET', '/api/v1/identity/auth/me'))
          as Map<String, dynamic>,
    );
    if (!user.isSupportedStaff ||
        user.id != _tokens?.user.id ||
        user.role != _tokens?.user.role ||
        user.tenantId != _tokens?.user.tenantId ||
        user.branchId != _tokens?.user.branchId) {
      await logout();
      throw const SessionExpiredException();
    }
    return user;
  }

  /// Refresh before sending, never replay a request that might have committed.
  Future<Object?> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> headers = const {},
  }) async {
    if (_tokens == null) throw const SessionExpiredException();
    if (_tokens!.expiresAt.isBefore(
      DateTime.now().toUtc().add(const Duration(seconds: 30)),
    )) {
      final pending = _refreshing ??= _refresh();
      try {
        await pending;
      } finally {
        if (identical(_refreshing, pending)) _refreshing = null;
      }
    }
    final tokens = _tokens;
    if (tokens == null) throw const SessionExpiredException();
    try {
      final result = await _client.requestJson(
        method,
        path,
        body: body,
        accessToken: tokens.accessToken,
        headers: headers,
      );
      if (!identical(_tokens, tokens)) throw const SessionExpiredException();
      return result;
    } on MainBackendException catch (error) {
      if (error.statusCode == 401) {
        if (identical(_tokens, tokens)) _tokens = null;
        throw const SessionExpiredException();
      }
      rethrow;
    }
  }

  Future<void> _refresh() async {
    final previous = _tokens;
    if (previous == null) throw const SessionExpiredException();
    try {
      final next = _parse(
        await _client.request(
          'POST',
          '/api/v1/identity/auth/refresh',
          body: {'refreshToken': previous.refreshToken},
        ),
      );
      if (!identical(_tokens, previous)) {
        await _revoke(next);
        throw const SessionExpiredException();
      }
      if (!next.user.isSupportedStaff || next.user.id != previous.user.id) {
        _tokens = null;
        await _revoke(next);
        throw const SessionExpiredException();
      }
      _tokens = next;
    } catch (error) {
      if (identical(_tokens, previous)) _tokens = null;
      if (error is MainBackendException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        throw const SessionExpiredException();
      }
      rethrow;
    }
  }

  Future<bool> logout() async {
    ++_generation;
    final tokens = _tokens;
    _tokens = null;
    return tokens == null || await _revoke(tokens);
  }

  Future<bool> _revoke(MainAuthTokens tokens) async {
    try {
      await _client.request(
        'POST',
        '/api/v1/identity/auth/logout',
        body: {'refreshToken': tokens.refreshToken},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  MainAuthTokens _parse(Map<String, dynamic> json) {
    try {
      return MainAuthTokens.fromJson(json);
    } catch (_) {
      throw const AuthenticationException('Phản hồi xác thực không hợp lệ.');
    }
  }
}
