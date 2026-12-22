import '../models/authentication_models.dart';
import '../models/main_branch.dart';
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
  String? _selectedBranchId;

  MainIdentity? get user => _tokens?.user;
  Uri get gatewayUrl => _client.baseUrl;

  /// Only for authenticated realtime transport; never persisted or logged.
  Future<String> realtimeAccessToken() async {
    await _ensureAccess();
    return _tokens!.accessToken;
  }

  String? get selectedBranchId =>
      user == null ? null : user!.branchId ?? _selectedBranchId;

  Future<List<MainBranch>> branches(String tenantCode) async {
    if (tenantCode.trim().isEmpty) {
      throw const AuthenticationException('Chưa cấu hình mã thương hiệu.');
    }
    final path = Uri(
      path: '/api/v1/identity/branches/active',
      queryParameters: {'tenantCode': tenantCode.trim()},
    );
    return _branchList(await _client.requestJson('GET', path.toString()));
  }

  /// The public card of a brand (`GET /api/v1/identity/public/brands`): its name and the logo its manager set on the website. Null when
  /// the brand is not listed (not active yet).
  Future<({String name, String? logoUrl})?> brand(String tenantId) async {
    final kept = _brand;
    if (kept != null &&
        kept.$1 == tenantId &&
        DateTime.now().difference(kept.$2) < const Duration(minutes: 10)) {
      return kept.$3;
    }
    final read = await _readBrand(tenantId);
    _brand = (tenantId, DateTime.now(), read);
    return read;
  }

  (String, DateTime, ({String name, String? logoUrl})?)? _brand;

  Future<({String name, String? logoUrl})?> _readBrand(String tenantId) async {
    final result = await _client.requestJson(
      'GET',
      '/api/v1/identity/public/brands',
    );
    final rows = result is List
        ? result
        : result is Map
        ? (result['items'] as List? ?? const [])
        : const [];
    for (final row in rows) {
      if (row is Map && row['id'] == tenantId) {
        final logo = (row['logoUrl'] as String?)?.trim();
        return (
          name: (row['name'] as String? ?? '').trim(),
          logoUrl: logo == null || logo.isEmpty ? null : logo,
        );
      }
    }
    return null;
  }

  /// The active branches of the signed-in account's own brand: the Backend takes the brand from the token, so an account of another
  /// brand than the configured one gets its own branches.
  Future<List<MainBranch>> ownBranches() async =>
      _branchList(await request('GET', '/api/v1/identity/branches/active'));

  static List<MainBranch> _branchList(Object? result) {
    if (result is! List) {
      throw const FormatException('Danh sách chi nhánh không hợp lệ.');
    }
    final branches = result
        .map((item) => MainBranch.fromJson(item as Map<String, dynamic>))
        .toList();
    if (branches.map((branch) => branch.id).toSet().length != branches.length) {
      throw const FormatException('Danh sách chi nhánh bị trùng.');
    }
    return branches;
  }

  Future<void> login(
    String account,
    String password, {
    String? branchId,
  }) async {
    final generation = ++_generation;
    _tokens = null;
    _selectedBranchId = null;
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
    if (branchId != null) {
      try {
        if (tokens.user.branchId != null && tokens.user.branchId != branchId) {
          throw const AuthenticationException(
            'Tài khoản không được phân công tại chi nhánh đã chọn.',
          );
        }
        final branch = MainBranch.fromJson(
          await _client.request(
            'GET',
            '/api/v1/identity/branches/${Uri.encodeComponent(branchId)}',
            accessToken: tokens.accessToken,
          ),
        );
        if (branch.id != branchId) {
          throw const FormatException('Chi nhánh không khớp.');
        }
        if (generation != _generation) throw const SessionExpiredException();
      } on FormatException {
        await _revoke(tokens);
        throw const AuthenticationException(
          'Chi nhánh không còn hoạt động hoặc thông tin đã thay đổi. Vui lòng tải lại.',
        );
      } catch (_) {
        await _revoke(tokens);
        rethrow;
      }
    }
    _selectedBranchId = branchId;
    _tokens = tokens;
  }

  /// The Backend gives a staff token its branch only after this second step (POST /identity/auth/active-branch); without it every
  /// branch call answers 403 "not assigned to a branch". Call it right after [login]. The branch picked at sign-in is sent; none
  /// means the branch of the account. A Backend that does not know the step yet (404/405) keeps the plain sign-in token.
  Future<void> activateBranch() async {
    final tokens = _tokens;
    if (tokens == null) throw const SessionExpiredException();
    final generation = _generation;
    try {
      final next = _parse(
        await _client.request(
          'POST',
          '/api/v1/identity/auth/active-branch',
          body: {'branchId': ?_selectedBranchId},
          accessToken: tokens.accessToken,
        ),
      );
      if (generation != _generation) throw const SessionExpiredException();
      if (!next.user.isSupportedStaff) {
        throw const AuthenticationException(
          'Tài khoản không có vai trò nhân viên hoặc chi nhánh phù hợp.',
        );
      }
      _tokens = next;
    } on MainBackendException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405) return;
      await _signOutQuietly(tokens);
      rethrow;
    } catch (_) {
      await _signOutQuietly(tokens);
      rethrow;
    }
  }

  Future<void> _signOutQuietly(MainAuthTokens tokens) async {
    if (identical(_tokens, tokens)) {
      _tokens = null;
      _selectedBranchId = null;
    }
    await _revoke(tokens);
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
    await _ensureAccess();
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

  Future<void> _ensureAccess() async {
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
    if (_tokens == null) throw const SessionExpiredException();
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

  /// Sets a new password for the signed-in account (the Backend checks the current one). It then ends every session of the account,
  /// so the caller signs in again with the new password.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await request(
      'POST',
      '/api/v1/identity/auth/change-password',
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmNewPassword': newPassword,
      },
    );
  }

  Future<bool> logout() async {
    ++_generation;
    final tokens = _tokens;
    _tokens = null;
    _selectedBranchId = null;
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
