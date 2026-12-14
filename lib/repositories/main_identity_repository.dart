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
    final result = await _client.requestJson('GET', path.toString());
    return _parseBranches(result);
  }

  /// Branches this signed-in staff member may work at (home + scheduled).
  /// Same contract as web `authApi.myBranches` — never the whole brand catalogue.
  Future<List<MainBranch>> myBranches() async {
    final result = await request('GET', '/api/v1/identity/auth/my-branches');
    return _parseBranches(result);
  }

  List<MainBranch> _parseBranches(Object? result) {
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
        // Prefer the scheduled+home set (same as web). Fall back to home-only
        // when my-branches is unavailable so a wrong catalogue pick is still refused.
        _tokens = tokens;
        List<MainBranch> allowed = const [];
        try {
          allowed = await myBranches();
        } catch (_) {
          allowed = const [];
        }
        if (generation != _generation) throw const SessionExpiredException();
        final permitted = allowed.any((b) => b.id == branchId) ||
            (allowed.isEmpty &&
                (tokens.user.branchId == null ||
                    tokens.user.branchId == branchId));
        if (!permitted) {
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
        _tokens = null;
        throw const AuthenticationException(
          'Chi nhánh không còn hoạt động hoặc thông tin đã thay đổi. Vui lòng tải lại.',
        );
      } catch (_) {
        await _revoke(tokens);
        _tokens = null;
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

  /// Clears mustChangePassword on the server and revokes every session — caller must sign in again.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    await request(
      'POST',
      '/api/v1/identity/auth/change-password',
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmNewPassword': confirmNewPassword,
      },
    );
    await logout();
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
