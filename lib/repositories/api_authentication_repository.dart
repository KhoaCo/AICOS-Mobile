import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/authentication_models.dart';
import '../models/staff_session.dart';
import '../services/token_store.dart';
import 'authentication_repository.dart';

class ApiAuthenticationRepository implements AuthenticationRepository {
  ApiAuthenticationRepository({
    required String baseUrl,
    required TokenStore tokenStore,
    http.Client? client,
    DateTime Function()? now,
  }) : _baseUri = Uri.parse(baseUrl),
       _tokenStore = tokenStore,
       _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  final Uri _baseUri;
  final TokenStore _tokenStore;
  final http.Client _client;
  final DateTime Function() _now;

  @override
  Future<AuthenticationResult> login({
    required String account,
    required String password,
    String? branchId,
  }) async {
    final response = await _client.post(
      _baseUri.resolve('/api/v1/identity/auth/login'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': account.trim(),
        'password': password,
        'branchId': branchId,
      }),
    );
    final payload = _decodeObject(response.body);
    if (response.statusCode != 200) {
      throw AuthenticationException(
        _readError(payload) ?? 'Không thể đăng nhập. Vui lòng thử lại.',
      );
    }

    if (payload['requiresBranchSelection'] == true) {
      final branches = (payload['branches'] as List<dynamic>? ?? const [])
          .map((item) => _branch(item as Map<String, dynamic>))
          .toList();
      if (branches.isEmpty) {
        throw const AuthenticationException(
          'Tài khoản chưa được phân công chi nhánh.',
        );
      }
      return BranchSelectionRequired(branches);
    }

    final staffJson = payload['staff'] as Map<String, dynamic>?;
    final accessToken = payload['accessToken'] as String?;
    final refreshToken = payload['refreshToken'] as String?;
    final accessExpiry = DateTime.tryParse('${payload['expiresAtUtc']}');
    final refreshExpiry = DateTime.tryParse(
      '${payload['refreshTokenExpiresAtUtc']}',
    );
    if (staffJson == null ||
        accessToken == null ||
        refreshToken == null ||
        accessExpiry == null ||
        refreshExpiry == null) {
      throw const AuthenticationException(
        'Phản hồi đăng nhập từ máy chủ không hợp lệ.',
      );
    }

    await _tokenStore.save(
      AuthTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
        accessTokenExpiresAt: accessExpiry,
        refreshTokenExpiresAt: refreshExpiry,
      ),
    );
    return AuthenticatedStaff(_staffSession(staffJson));
  }

  @override
  Future<StaffSession?> restoreSession() async {
    final tokens = await _tokenStore.read();
    if (tokens == null) return null;

    final now = _now().toUtc();
    if (!tokens.refreshTokenExpiresAt.toUtc().isAfter(now)) {
      await _tokenStore.clear();
      return null;
    }

    if (!tokens.accessTokenExpiresAt.toUtc().isAfter(
      now.add(const Duration(seconds: 30)),
    )) {
      return await _refresh(tokens.refreshToken);
    }

    final response = await _client.get(
      _baseUri.resolve('/api/v1/identity/auth/me'),
      headers: {'Authorization': 'Bearer ${tokens.accessToken}'},
    );
    if (response.statusCode == 200) {
      return _staffSession(_decodeObject(response.body));
    }
    if (response.statusCode == 401) {
      return await _refresh(tokens.refreshToken);
    }
    if (response.statusCode == 403) {
      await _tokenStore.clear();
      return null;
    }

    throw const AuthenticationException(
      'Không thể kiểm tra phiên đăng nhập. Vui lòng thử lại.',
    );
  }

  @override
  Future<bool> logout() async {
    final tokens = await _tokenStore.read();
    if (tokens == null) {
      await _tokenStore.clear();
      return true;
    }

    try {
      final response = await _client.post(
        _baseUri.resolve('/api/v1/identity/auth/logout'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': tokens.refreshToken}),
      );
      return response.statusCode == 204 || response.statusCode == 200;
    } catch (_) {
      return false;
    } finally {
      await _tokenStore.clear();
    }
  }

  Future<StaffSession?> _refresh(String refreshToken) async {
    final response = await _client.post(
      _baseUri.resolve('/api/v1/identity/auth/refresh'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'refreshToken': refreshToken}),
    );
    if (response.statusCode == 401 || response.statusCode == 409) {
      await _tokenStore.clear();
      return null;
    }
    if (response.statusCode != 200) {
      throw const AuthenticationException(
        'Không thể làm mới phiên đăng nhập. Vui lòng thử lại.',
      );
    }

    final payload = _decodeObject(response.body);
    final staffJson = payload['staff'] as Map<String, dynamic>?;
    final accessToken = payload['accessToken'] as String?;
    final newRefreshToken = payload['refreshToken'] as String?;
    final accessExpiry = DateTime.tryParse('${payload['expiresAtUtc']}');
    final refreshExpiry = DateTime.tryParse(
      '${payload['refreshTokenExpiresAtUtc']}',
    );
    if (staffJson == null ||
        accessToken == null ||
        newRefreshToken == null ||
        accessExpiry == null ||
        refreshExpiry == null) {
      throw const AuthenticationException(
        'Phản hồi làm mới phiên từ máy chủ không hợp lệ.',
      );
    }

    final updatedTokens = AuthTokens(
      accessToken: accessToken,
      refreshToken: newRefreshToken,
      accessTokenExpiresAt: accessExpiry,
      refreshTokenExpiresAt: refreshExpiry,
    );
    await _tokenStore.save(updatedTokens);
    return _staffSession(staffJson);
  }

  StaffBranch _branch(Map<String, dynamic> json) => StaffBranch(
    id: '${json['id']}',
    code: '${json['code']}',
    name: '${json['name']}',
  );

  StaffSession _staffSession(Map<String, dynamic> json) => StaffSession(
    staffCode: '${json['email']}',
    staffName: '${json['fullName']}',
    role: _role('${json['role']}'),
    branchName: 'AICOS Coffee · ${json['branchName']}',
    shift: StaffShift.current(),
  );

  StaffRole _role(String role) => switch (role.toLowerCase()) {
    'waiter' => StaffRole.waiter,
    'cashier' || 'manager' || 'systemadmin' => StaffRole.cashier,
    _ => throw const AuthenticationException(
      'Vai trò tài khoản chưa được hỗ trợ trên AICOS Staff.',
    ),
  };

  Map<String, dynamic> _decodeObject(String body) {
    if (body.trim().isEmpty) return const {};
    try {
      final value = jsonDecode(body);
      return value is Map<String, dynamic> ? value : const {};
    } on FormatException {
      return const {};
    }
  }

  String? _readError(Map<String, dynamic> payload) =>
      payload['detail'] as String? ?? payload['title'] as String?;
}
