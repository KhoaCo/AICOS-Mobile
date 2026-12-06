import 'dart:async';
import 'dart:convert';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> userJson({String role = 'Cashier'}) => {
  'id': 'user-id',
  'fullName': 'Thu ngân thử nghiệm',
  'email': 'cashier@example.test',
  'role': role,
  'tenantId': 'tenant-id',
  'branchId': 'branch-id',
  'mustChangePassword': false,
};

http.Response authResponse({
  bool expired = false,
  String role = 'Cashier',
  String access = 'test-access',
  String refresh = 'test-refresh',
}) => http.Response(
  jsonEncode({
    'accessToken': access,
    'refreshToken': refresh,
    'tokenType': 'Bearer',
    'accessTokenExpiresAtUtc': DateTime.now()
        .toUtc()
        .add(Duration(minutes: expired ? -5 : 15))
        .toIso8601String(),
    'refreshTokenExpiresAtUtc': DateTime.now()
        .toUtc()
        .add(const Duration(days: 1))
        .toIso8601String(),
    'user': userJson(role: role),
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

MainIdentityRepository repository(MockClient client) => MainIdentityRepository(
  MainBackendClient(
    baseUrl: Uri.parse('https://gateway.example.test'),
    client: client,
  ),
);

void main() {
  for (final entry in {
    'tenant.awaiting_payment': 'chờ xác nhận thanh toán gói dịch vụ',
    'tenant.deleted': 'đã ngừng hoạt động',
  }.entries) {
    test('main tenant restriction ${entry.key} stays signed out', () async {
      final repo = repository(
        MockClient(
          (request) async => http.Response(
            jsonEncode({'errorCode': entry.key}),
            403,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      await expectLater(
        repo.login('cashier', 'secret'),
        throwsA(
          isA<MainBackendException>().having(
            (error) => error.message,
            'Vietnamese tenant restriction',
            contains(entry.value),
          ),
        ),
      );
      expect(repo.user, isNull);
    });
  }

  test(
    'changed server role requires reauthentication instead of reusing old JWT claims',
    () async {
      final repo = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.endsWith('/logout')) {
            return http.Response('', 204);
          }
          return http.Response(
            jsonEncode(userJson(role: 'BranchManager')),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      await repo.login('cashier', 'secret');
      await expectLater(
        repo.currentUser(),
        throwsA(isA<SessionExpiredException>()),
      );
      expect(repo.user, isNull);
    },
  );

  test(
    'main login contract, bearer me and logout; no demo session data',
    () async {
      final requests = <http.Request>[];
      final repo = repository(
        MockClient((request) async {
          requests.add(request);
          switch (request.url.path) {
            case '/api/v1/identity/auth/login':
              expect(jsonDecode(request.body), {
                'login': 'cashier',
                'password': ' secret ',
              });
              expect(request.headers.containsKey('Authorization'), isFalse);
              return authResponse();
            case '/api/v1/identity/auth/me':
              expect(request.headers['Authorization'], 'Bearer test-access');
              return http.Response(
                jsonEncode(userJson()),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            case '/api/v1/identity/auth/logout':
              expect(jsonDecode(request.body), {
                'refreshToken': 'test-refresh',
              });
              return http.Response('', 204);
            default:
              throw StateError('Unexpected endpoint');
          }
        }),
      );
      await repo.login(' cashier ', ' secret ');
      expect(repo.user!.role, 'Cashier');
      expect((await repo.currentUser()).branchId, 'branch-id');
      expect(await repo.logout(), isTrue);
      expect(repo.user, isNull);
      expect(requests.length, 3);
      await expectLater(
        repo.currentUser(),
        throwsA(isA<SessionExpiredException>()),
      );
    },
  );

  test('expired access token refreshes once for concurrent requests', () async {
    var refreshes = 0;
    final repo = repository(
      MockClient((request) async {
        if (request.url.path.endsWith('/login')) {
          return authResponse(expired: true);
        }
        if (request.url.path.endsWith('/refresh')) {
          refreshes++;
          await Future<void>.delayed(Duration.zero);
          expect(jsonDecode(request.body), {'refreshToken': 'test-refresh'});
          return authResponse(
            access: 'rotated-access',
            refresh: 'rotated-refresh',
          );
        }
        expect(request.headers['Authorization'], 'Bearer rotated-access');
        return http.Response(
          jsonEncode(userJson()),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    await repo.login('cashier', 'secret');
    await Future.wait([repo.currentUser(), repo.currentUser()]);
    expect(refreshes, 1);
  });

  test('401 clears online session; no fallback to demo', () async {
    final repo = repository(
      MockClient(
        (request) async => request.url.path.endsWith('/login')
            ? authResponse()
            : http.Response('{}', 401),
      ),
    );
    await repo.login('cashier', 'secret');
    await expectLater(
      repo.currentUser(),
      throwsA(isA<SessionExpiredException>()),
    );
    expect(repo.user, isNull);
  });

  test(
    'rejected refresh expires session instead of retaining old token',
    () async {
      final repo = repository(
        MockClient(
          (request) async => request.url.path.endsWith('/login')
              ? authResponse(expired: true)
              : http.Response('{}', 401),
        ),
      );
      await repo.login('cashier', 'secret');
      await expectLater(
        repo.currentUser(),
        throwsA(isA<SessionExpiredException>()),
      );
      expect(repo.user, isNull);
    },
  );

  test('unsupported customer role revokes issued session', () async {
    var revoked = false;
    final repo = repository(
      MockClient((request) async {
        if (request.url.path.endsWith('/login')) {
          return authResponse(role: 'Customer');
        }
        revoked = true;
        return http.Response('', 204);
      }),
    );
    await expectLater(
      repo.login('customer', 'secret'),
      throwsA(isA<AuthenticationException>()),
    );
    expect(repo.user, isNull);
    expect(revoked, isTrue);
  });

  test('logout clears memory even if server is unavailable', () async {
    final repo = repository(
      MockClient(
        (request) async => request.url.path.endsWith('/login')
            ? authResponse()
            : http.Response('{}', 503),
      ),
    );
    await repo.login('cashier', 'secret');
    expect(await repo.logout(), isFalse);
    expect(repo.user, isNull);
  });

  test('late refresh cannot restore session after logout', () async {
    final pending = Completer<http.Response>();
    final started = Completer<void>();
    final revoked = <String>[];
    final repo = repository(
      MockClient((request) async {
        if (request.url.path.endsWith('/login')) {
          return authResponse(expired: true);
        }
        if (request.url.path.endsWith('/refresh')) {
          started.complete();
          return pending.future;
        }
        revoked.add(
          (jsonDecode(request.body) as Map)['refreshToken'] as String,
        );
        return http.Response('', 204);
      }),
    );
    await repo.login('cashier', 'secret');
    final refresh = expectLater(
      repo.currentUser(),
      throwsA(isA<SessionExpiredException>()),
    );
    await started.future;
    await repo.logout();
    pending.complete(authResponse(refresh: 'new-refresh'));
    await refresh;
    expect(repo.user, isNull);
    expect(revoked, ['test-refresh', 'new-refresh']);
  });

  test(
    'problem details are translated and never echo sensitive body',
    () async {
      var calls = 0;
      final repo = repository(
        MockClient((_) async {
          calls++;
          return http.Response(
            jsonEncode({
              'errorCode': 'account.temporarily_locked',
              'detail': 'sensitive server detail',
            }),
            403,
          );
        }),
      );
      await expectLater(
        repo.login('cashier', 'secret'),
        throwsA(
          isA<AuthenticationException>().having(
            (e) => e.message,
            'Vietnamese error',
            'Tài khoản tạm khóa. Vui lòng thử lại sau.',
          ),
        ),
      );
      expect(calls, 1);
    },
  );

  test('invalid DTO fails closed and redirects are not followed', () async {
    final repo = repository(
      MockClient((request) async {
        expect(request.followRedirects, isFalse);
        return http.Response('{"accessToken":"partial"}', 200);
      }),
    );
    await expectLater(
      repo.login('cashier', 'secret'),
      throwsA(isA<AuthenticationException>()),
    );
    expect(repo.user, isNull);
  });

  group('active branch after sign-in', () {
    MockClient gateway({
      required List<http.Request> seen,
      required http.Response Function(http.Request) activeBranch,
    }) => MockClient((request) async {
      seen.add(request);
      switch (request.url.path) {
        case '/api/v1/identity/auth/login':
          return authResponse();
        case '/api/v1/identity/auth/active-branch':
          return activeBranch(request);
        case '/api/v1/identity/branches/branch-id':
          return http.Response(
            jsonEncode({
              'id': 'branch-id',
              'name': 'Chi nhánh',
              'code': 'B01',
              'status': 'Active',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        case '/api/v1/identity/auth/me':
          return http.Response(
            jsonEncode(userJson()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        case '/api/v1/identity/auth/logout':
          return http.Response('', 204);
      }
      throw StateError('Unexpected endpoint');
    });

    test('adopts the branch token and sends the chosen branch', () async {
      final seen = <http.Request>[];
      final repo = repository(
        gateway(
          seen: seen,
          activeBranch: (request) {
            expect(request.headers['Authorization'], 'Bearer test-access');
            expect(jsonDecode(request.body), {'branchId': 'branch-id'});
            return authResponse(access: 'branch-access');
          },
        ),
      );
      await repo.login('cashier', 'secret', branchId: 'branch-id');
      await repo.activateBranch();
      expect(repo.selectedBranchId, 'branch-id');
      expect(
        seen.where((r) => r.url.path.endsWith('/active-branch')),
        hasLength(1),
      );
      await repo.currentUser();
      final me = seen.lastWhere((r) => r.url.path.endsWith('/me'));
      expect(me.headers['Authorization'], 'Bearer branch-access');
    });

    test('without a picked branch the account own branch is used', () async {
      final seen = <http.Request>[];
      final repo = repository(
        gateway(
          seen: seen,
          activeBranch: (request) {
            expect(jsonDecode(request.body), <String, dynamic>{});
            return authResponse(access: 'branch-access');
          },
        ),
      );
      await repo.login('cashier', 'secret');
      await repo.activateBranch();
      expect(repo.user!.role, 'Cashier');
    });

    test('an older backend without the step keeps the sign-in token', () async {
      final seen = <http.Request>[];
      final repo = repository(
        gateway(seen: seen, activeBranch: (_) => http.Response('', 404)),
      );
      await repo.login('cashier', 'secret', branchId: 'branch-id');
      await repo.activateBranch();
      expect(repo.user, isNotNull);
      await repo.currentUser();
      final me = seen.lastWhere((r) => r.url.path.endsWith('/me'));
      expect(me.headers['Authorization'], 'Bearer test-access');
    });

    test('a refused branch signs the account out again', () async {
      final seen = <http.Request>[];
      final repo = repository(
        gateway(
          seen: seen,
          activeBranch: (_) => http.Response(
            jsonEncode({'errorCode': 'branch.not_assigned'}),
            403,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      await expectLater(
        (() async {
          await repo.login('cashier', 'secret', branchId: 'branch-id');
          await repo.activateBranch();
        })(),
        throwsA(isA<MainBackendException>()),
      );
      expect(repo.user, isNull);
      expect(seen.any((r) => r.url.path.endsWith('/logout')), isTrue);
    });
  });
}
