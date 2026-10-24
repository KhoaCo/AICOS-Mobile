import 'dart:convert';

import 'package:aicos_mobile/services/authenticated_api_client.dart';
import 'package:aicos_mobile/services/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('adds bearer token to authenticated requests', () async {
    final store = _MemoryTokenStore()..tokens = _validTokens();
    final client = AuthenticatedApiClient(
      baseUrl: 'http://localhost:8080',
      tokenStore: store,
      now: _now,
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/tables/map');
        expect(request.headers['authorization'], 'Bearer access-token');
        return http.Response('{}', 200);
      }),
    );

    expect((await client.get('/api/v1/tables/map')).statusCode, 200);
  });

  test('refreshes an expiring token before sending the request', () async {
    final store = _MemoryTokenStore()
      ..tokens = _validTokens(
        accessExpiry: DateTime.utc(2026, 10, 23, 10, 0, 20),
      );
    var requestCount = 0;
    final client = AuthenticatedApiClient(
      baseUrl: 'http://localhost:8080',
      tokenStore: store,
      now: _now,
      client: MockClient((request) async {
        requestCount++;
        if (request.url.path.endsWith('/refresh')) return _refreshResponse();
        expect(request.headers['authorization'], 'Bearer new-access-token');
        return http.Response('{}', 200);
      }),
    );

    expect((await client.get('/api/v1/tables/map')).statusCode, 200);
    expect(requestCount, 2);
    expect(store.tokens?.refreshToken, 'new-refresh-token');
  });

  test('refreshes and retries exactly once after unauthorized', () async {
    final store = _MemoryTokenStore()..tokens = _validTokens();
    var tableRequests = 0;
    var refreshRequests = 0;
    final client = AuthenticatedApiClient(
      baseUrl: 'http://localhost:8080',
      tokenStore: store,
      now: _now,
      client: MockClient((request) async {
        if (request.url.path.endsWith('/refresh')) {
          refreshRequests++;
          return _refreshResponse();
        }
        tableRequests++;
        return http.Response('', tableRequests == 1 ? 401 : 200);
      }),
    );

    expect((await client.get('/api/v1/tables/map')).statusCode, 200);
    expect(tableRequests, 2);
    expect(refreshRequests, 1);
  });

  test('clears expired session without making a network request', () async {
    final store = _MemoryTokenStore()
      ..tokens = _validTokens(refreshExpiry: DateTime.utc(2026, 10, 23, 10));
    final client = AuthenticatedApiClient(
      baseUrl: 'http://localhost:8080',
      tokenStore: store,
      now: _now,
      client: MockClient((_) async {
        fail('Network must not be called for an expired refresh token.');
      }),
    );

    await expectLater(
      client.get('/api/v1/tables/map'),
      throwsA(isA<SessionExpiredException>()),
    );
    expect(store.tokens, isNull);
  });
}

DateTime _now() => DateTime.utc(2026, 10, 23, 10);

AuthTokens _validTokens({DateTime? accessExpiry, DateTime? refreshExpiry}) =>
    AuthTokens(
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      accessTokenExpiresAt: accessExpiry ?? DateTime.utc(2026, 10, 23, 11),
      refreshTokenExpiresAt: refreshExpiry ?? DateTime.utc(2026, 10, 30),
    );

http.Response _refreshResponse() => http.Response(
  jsonEncode({
    'accessToken': 'new-access-token',
    'expiresAtUtc': '2026-10-23T11:00:00Z',
    'refreshToken': 'new-refresh-token',
    'refreshTokenExpiresAtUtc': '2026-10-30T10:00:00Z',
  }),
  200,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

class _MemoryTokenStore implements TokenStore {
  AuthTokens? tokens;

  @override
  Future<void> clear() async => tokens = null;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> save(AuthTokens value) async => tokens = value;
}
