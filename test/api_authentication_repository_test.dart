import 'dart:convert';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/staff_session.dart';
import 'package:aicos_mobile/repositories/api_authentication_repository.dart';
import 'package:aicos_mobile/services/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('stores tokens and maps a cashier login response', () async {
    final tokenStore = MemoryTokenStore();
    final repository = ApiAuthenticationRepository(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/identity/auth/login');
        expect(jsonDecode(request.body)['email'], 'cashier@aicos.test');
        return http.Response(
          jsonEncode({
            'requiresBranchSelection': false,
            'accessToken': 'access-token',
            'expiresAtUtc': '2026-10-23T10:30:00Z',
            'refreshToken': 'refresh-token',
            'refreshTokenExpiresAtUtc': '2026-10-30T10:00:00Z',
            'staff': {
              'userId': 'user-id',
              'fullName': 'Thùy Linh',
              'email': 'cashier@aicos.test',
              'role': 'Cashier',
              'tenantId': 'tenant-id',
              'branchId': 'branch-id',
              'branchCode': 'HCR',
              'branchName': 'Hồ Con Rùa',
            },
            'branches': <Object>[],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final result = await repository.login(
      account: 'cashier@aicos.test',
      password: 'secret',
    );

    expect(result, isA<AuthenticatedStaff>());
    final session = (result as AuthenticatedStaff).session;
    expect(session.staffName, 'Thùy Linh');
    expect(session.role, StaffRole.cashier);
    expect(session.branchName, 'AICOS Coffee · Hồ Con Rùa');
    expect(tokenStore.tokens?.refreshToken, 'refresh-token');
  });

  test('returns server branches without storing incomplete tokens', () async {
    final tokenStore = MemoryTokenStore();
    final repository = ApiAuthenticationRepository(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'requiresBranchSelection': true,
            'branches': [
              {'id': 'branch-id', 'code': 'HCR', 'name': 'Hồ Con Rùa'},
            ],
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );

    final result = await repository.login(
      account: 'manager@aicos.test',
      password: 'secret',
    );

    expect(result, isA<BranchSelectionRequired>());
    expect((result as BranchSelectionRequired).branches.single.code, 'HCR');
    expect(tokenStore.tokens, isNull);
  });

  test('turns an unauthorized response into an authentication exception', () {
    final repository = ApiAuthenticationRepository(
      baseUrl: 'http://localhost:8080',
      tokenStore: MemoryTokenStore(),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'detail': 'Email or password is incorrect.'}),
          401,
        ),
      ),
    );

    final action = repository.login(
      account: 'wrong@aicos.test',
      password: 'wrong',
    );

    expect(action, throwsA(isA<AuthenticationException>()));
  });

  test('restores a valid session through auth me', () async {
    final tokenStore = MemoryTokenStore()
      ..tokens = _tokens(
        accessExpiry: DateTime.utc(2026, 10, 23, 11),
        refreshExpiry: DateTime.utc(2026, 10, 30),
      );
    final repository = ApiAuthenticationRepository(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      now: () => DateTime.utc(2026, 10, 23, 10),
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/identity/auth/me');
        expect(request.headers['authorization'], 'Bearer access-token');
        return _jsonResponse(_staffJson());
      }),
    );

    final session = await repository.restoreSession();

    expect(session?.staffName, 'Thùy Linh');
    expect(session?.role, StaffRole.cashier);
  });

  test(
    'refreshes an expiring access token and rotates stored tokens',
    () async {
      final tokenStore = MemoryTokenStore()
        ..tokens = _tokens(
          accessExpiry: DateTime.utc(2026, 10, 23, 10, 0, 20),
          refreshExpiry: DateTime.utc(2026, 10, 30),
        );
      final repository = ApiAuthenticationRepository(
        baseUrl: 'http://localhost:8080',
        tokenStore: tokenStore,
        now: () => DateTime.utc(2026, 10, 23, 10),
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/identity/auth/refresh');
          expect(jsonDecode(request.body)['refreshToken'], 'refresh-token');
          return _refreshResponse();
        }),
      );

      final session = await repository.restoreSession();

      expect(session?.staffName, 'Thùy Linh');
      expect(tokenStore.tokens?.accessToken, 'new-access-token');
      expect(tokenStore.tokens?.refreshToken, 'new-refresh-token');
    },
  );

  test('refreshes after auth me returns unauthorized', () async {
    final tokenStore = MemoryTokenStore()
      ..tokens = _tokens(
        accessExpiry: DateTime.utc(2026, 10, 23, 11),
        refreshExpiry: DateTime.utc(2026, 10, 30),
      );
    var requestCount = 0;
    final repository = ApiAuthenticationRepository(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      now: () => DateTime.utc(2026, 10, 23, 10),
      client: MockClient((request) async {
        requestCount++;
        if (request.url.path.endsWith('/me')) return http.Response('', 401);
        expect(request.url.path, '/api/v1/identity/auth/refresh');
        return _refreshResponse();
      }),
    );

    final session = await repository.restoreSession();

    expect(session, isNotNull);
    expect(requestCount, 2);
    expect(tokenStore.tokens?.refreshToken, 'new-refresh-token');
  });

  test('clears an expired refresh token without calling backend', () async {
    final tokenStore = MemoryTokenStore()
      ..tokens = _tokens(
        accessExpiry: DateTime.utc(2026, 10, 23, 9),
        refreshExpiry: DateTime.utc(2026, 10, 23, 10),
      );
    final repository = ApiAuthenticationRepository(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      now: () => DateTime.utc(2026, 10, 23, 10),
      client: MockClient((_) async {
        fail('Backend must not be called for an expired refresh token.');
      }),
    );

    expect(await repository.restoreSession(), isNull);
    expect(tokenStore.tokens, isNull);
  });

  test(
    'revokes refresh token and always clears local tokens on logout',
    () async {
      final tokenStore = MemoryTokenStore()
        ..tokens = _tokens(
          accessExpiry: DateTime.utc(2026, 10, 23, 11),
          refreshExpiry: DateTime.utc(2026, 10, 30),
        );
      final repository = ApiAuthenticationRepository(
        baseUrl: 'http://localhost:8080',
        tokenStore: tokenStore,
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/identity/auth/logout');
          expect(jsonDecode(request.body)['refreshToken'], 'refresh-token');
          return http.Response('', 204);
        }),
      );

      expect(await repository.logout(), isTrue);
      expect(tokenStore.tokens, isNull);
    },
  );
}

AuthTokens _tokens({
  required DateTime accessExpiry,
  required DateTime refreshExpiry,
}) => AuthTokens(
  accessToken: 'access-token',
  refreshToken: 'refresh-token',
  accessTokenExpiresAt: accessExpiry,
  refreshTokenExpiresAt: refreshExpiry,
);

Map<String, dynamic> _staffJson() => {
  'userId': 'user-id',
  'fullName': 'Thùy Linh',
  'email': 'cashier@aicos.test',
  'role': 'Cashier',
  'tenantId': 'tenant-id',
  'branchId': 'branch-id',
  'branchCode': 'HCR',
  'branchName': 'Hồ Con Rùa',
};

http.Response _jsonResponse(
  Map<String, dynamic> body, {
  int statusCode = 200,
}) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

http.Response _refreshResponse() => _jsonResponse({
  'accessToken': 'new-access-token',
  'expiresAtUtc': '2026-10-23T11:00:00Z',
  'refreshToken': 'new-refresh-token',
  'refreshTokenExpiresAtUtc': '2026-10-30T10:00:00Z',
  'staff': _staffJson(),
});

class MemoryTokenStore implements TokenStore {
  AuthTokens? tokens;

  @override
  Future<void> clear() async => tokens = null;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> save(AuthTokens value) async => tokens = value;
}
