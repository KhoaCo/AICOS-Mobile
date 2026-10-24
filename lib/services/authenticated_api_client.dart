import 'dart:convert';

import 'package:http/http.dart' as http;

import 'token_store.dart';

class AuthenticatedApiClient {
  AuthenticatedApiClient({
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

  Future<AuthTokens>? _refreshInFlight;

  Future<http.Response> get(String path) => _send('GET', path);

  Future<http.Response> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
  }) async {
    var tokens = await _requireUsableTokens();
    var response = await _request(method, path, tokens.accessToken, body);
    if (response.statusCode != 401) return response;

    tokens = await _refresh(tokens.refreshToken);
    return _request(method, path, tokens.accessToken, body);
  }

  Future<AuthTokens> _requireUsableTokens() async {
    final tokens = await _tokenStore.read();
    if (tokens == null) throw const SessionExpiredException();

    final now = _now().toUtc();
    if (!tokens.refreshTokenExpiresAt.toUtc().isAfter(now)) {
      await _tokenStore.clear();
      throw const SessionExpiredException();
    }
    if (!tokens.accessTokenExpiresAt.toUtc().isAfter(
      now.add(const Duration(seconds: 30)),
    )) {
      return _refresh(tokens.refreshToken);
    }
    return tokens;
  }

  Future<AuthTokens> _refresh(String refreshToken) {
    final activeRefresh = _refreshInFlight;
    if (activeRefresh != null) return activeRefresh;

    final refresh = _performRefresh(refreshToken);
    _refreshInFlight = refresh;
    return refresh.whenComplete(() {
      if (identical(_refreshInFlight, refresh)) _refreshInFlight = null;
    });
  }

  Future<AuthTokens> _performRefresh(String refreshToken) async {
    final response = await _client.post(
      _baseUri.resolve('/api/v1/identity/auth/refresh'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'refreshToken': refreshToken}),
    );
    if (response.statusCode == 401 || response.statusCode == 409) {
      await _tokenStore.clear();
      throw const SessionExpiredException();
    }
    if (response.statusCode != 200) {
      throw ApiRequestException(
        statusCode: response.statusCode,
        message: 'Không thể làm mới phiên đăng nhập.',
      );
    }

    final payload = _decodeObject(response.body);
    final accessToken = payload['accessToken'] as String?;
    final newRefreshToken = payload['refreshToken'] as String?;
    final accessExpiry = DateTime.tryParse('${payload['expiresAtUtc']}');
    final refreshExpiry = DateTime.tryParse(
      '${payload['refreshTokenExpiresAtUtc']}',
    );
    if (accessToken == null ||
        newRefreshToken == null ||
        accessExpiry == null ||
        refreshExpiry == null) {
      throw const ApiRequestException(
        message: 'Phản hồi làm mới phiên không hợp lệ.',
      );
    }

    final tokens = AuthTokens(
      accessToken: accessToken,
      refreshToken: newRefreshToken,
      accessTokenExpiresAt: accessExpiry,
      refreshTokenExpiresAt: refreshExpiry,
    );
    await _tokenStore.save(tokens);
    return tokens;
  }

  Future<http.Response> _request(
    String method,
    String path,
    String accessToken,
    Object? body,
  ) {
    final uri = _baseUri.resolve(path);
    final headers = {
      'Authorization': 'Bearer $accessToken',
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };
    return switch (method) {
      'GET' => _client.get(uri, headers: headers),
      'POST' => _client.post(
        uri,
        headers: headers,
        body: body == null ? null : jsonEncode(body),
      ),
      _ => throw ArgumentError.value(method, 'method'),
    };
  }

  Map<String, dynamic> _decodeObject(String body) {
    if (body.trim().isEmpty) return const {};
    try {
      final value = jsonDecode(body);
      return value is Map<String, dynamic> ? value : const {};
    } on FormatException {
      return const {};
    }
  }
}

class SessionExpiredException implements Exception {
  const SessionExpiredException();

  @override
  String toString() => 'Phiên đăng nhập đã hết hạn.';
}

class ApiRequestException implements Exception {
  const ApiRequestException({required this.message, this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
