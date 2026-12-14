import 'dart:convert';

import 'package:aicos_mobile/controllers/main_staff_controller.dart';
import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/main_branch.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_identity_repository_test.dart'
    show repository, authResponse, userJson;

http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test(
    'BrandAdmin floor plan starts with the branch selected at login',
    () async {
      var expectedBranch = 'selected';
      final identity = repository(
        MockClient((request) async {
          final user = {...userJson(role: 'BrandAdmin'), 'branchId': null};
          if (request.url.path.endsWith('/login')) {
            final json =
                jsonDecode(authResponse().body) as Map<String, dynamic>;
            json['user'] = user;
            return jsonResponse(json);
          }
          if (request.url.path.endsWith('/me')) return jsonResponse(user);
          if (request.url.path.endsWith('/branches/active')) {
            return jsonResponse([
              {'id': 'first', 'name': 'First', 'status': 'Active'},
              {'id': 'selected', 'name': 'Selected', 'status': 'Active'},
            ]);
          }
          if (request.url.path.endsWith('/branches/selected')) {
            return jsonResponse({
              'id': 'selected',
              'name': 'Selected',
              'status': 'Active',
            });
          }
          expect(request.url.queryParameters['branchId'], expectedBranch);
          if (request.url.path.endsWith('/floor-plan')) {
            return jsonResponse({'branchId': expectedBranch, 'areas': []});
          }
          return jsonResponse([]);
        }),
      );
      await identity.login('admin', 'secret', branchId: 'selected');
      final controller = MainStaffController(
        MainOperationsRepository(identity),
      );
      addTearDown(controller.dispose);
      await controller.initialize(0);
      expect(controller.error, isNull);
      expect(controller.branchId, 'selected');
      expect(controller.branchName, 'Selected');
      expectedBranch = 'first';
      await controller.selectBranch('first', 0);
      await controller.initialize(0);
      expect(controller.error, isNull);
      expect(controller.branchId, 'first');
    },
  );

  test(
    'suspended branch between listing and login is rejected and revoked',
    () async {
      var revoked = false;
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.endsWith('/logout')) {
            revoked = true;
            return http.Response('', 204);
          }
          return jsonResponse({
            'id': 'branch-id',
            'name': 'Local',
            'status': 'Suspended',
          });
        }),
      );
      await expectLater(
        identity.login('cashier', 'secret', branchId: 'branch-id'),
        throwsA(isA<AuthenticationException>()),
      );
      expect(revoked, isTrue);
      expect(identity.user, isNull);
    },
  );

  test('public branch lookup uses tenant query and no bearer token', () async {
    final repo = repository(
      MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/v1/identity/branches/active');
        expect(request.url.queryParameters, {'tenantCode': 'brand test'});
        expect(request.headers.containsKey('Authorization'), isFalse);
        return jsonResponse([
          {'id': 'b1', 'name': 'Tầng trệt', 'status': 'Active'},
        ]);
      }),
    );
    expect((await repo.branches(' brand test ')).single.name, 'Tầng trệt');
    expect(repo.user, isNull);
  });

  test(
    'empty branch results stay empty instead of using demo branches',
    () async {
      final repo = repository(MockClient((_) async => jsonResponse([])));
      expect(await repo.branches('brand'), isEmpty);
    },
  );

  test('invalid, inactive and duplicate branches are rejected', () async {
    expect(
      () => MainBranch.fromJson({'id': '', 'name': 'A', 'status': 'Active'}),
      throwsFormatException,
    );
    expect(
      () =>
          MainBranch.fromJson({'id': 'b', 'name': 'A', 'status': 'Suspended'}),
      throwsFormatException,
    );
    final repo = repository(
      MockClient(
        (_) async => jsonResponse([
          {'id': 'b', 'name': 'A', 'status': 'Active'},
          {'id': 'b', 'name': 'B', 'status': 'Active'},
        ]),
      ),
    );
    await expectLater(repo.branches('brand'), throwsFormatException);
  });

  test(
    'wrong staff branch revokes login session and never changes JWT scope',
    () async {
      final paths = <String>[];
      final repo = repository(
        MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path.endsWith('/login')) return authResponse();
          return http.Response('', 204);
        }),
      );
      await expectLater(
        repo.login('cashier', 'secret', branchId: 'other-branch'),
        throwsA(isA<AuthenticationException>()),
      );
      expect(repo.user, isNull);
      expect(repo.selectedBranchId, isNull);
      expect(paths.first, '/api/v1/identity/auth/login');
      expect(paths.last, '/api/v1/identity/auth/logout');
      expect(repo.user, isNull);
    },
  );

  test(
    'valid branch is revalidated with issued bearer before accepting login',
    () async {
      final repo = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            expect(jsonDecode(request.body), {
              'login': 'cashier',
              'password': 'secret',
            });
            return authResponse();
          }
          if (request.url.path.endsWith('/logout')) {
            return http.Response('', 204);
          }
          expect(request.headers['Authorization'], 'Bearer test-access');
          return jsonResponse({
            'id': 'branch-id',
            'name': 'Local',
            'status': 'Active',
          });
        }),
      );
      await repo.login('cashier', 'secret', branchId: 'branch-id');
      expect(repo.selectedBranchId, 'branch-id');
      await repo.logout();
      expect(repo.selectedBranchId, isNull);
    },
  );

  test(
    'branch denied by server revokes session and leaves user signed out',
    () async {
      var revoked = false;
      final repo = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.endsWith('/logout')) {
            revoked = true;
            return http.Response('', 204);
          }
          return jsonResponse({}, 403);
        }),
      );
      await expectLater(
        repo.login('cashier', 'secret', branchId: 'branch-id'),
        throwsA(isA<AuthenticationException>()),
      );
      expect(revoked, isTrue);
      expect(repo.user, isNull);
    },
  );

  test(
    'BrandAdmin selected branch does not overwrite identity branch claims',
    () async {
      final repo = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            final json =
                jsonDecode(authResponse().body) as Map<String, dynamic>;
            json['user'] = {...userJson(role: 'BrandAdmin'), 'branchId': null};
            return jsonResponse(json);
          }
          return jsonResponse({
            'id': 'selected-id',
            'name': 'Local',
            'status': 'Active',
          });
        }),
      );
      await repo.login('admin', 'secret', branchId: 'selected-id');
      expect(repo.user!.branchId, isNull);
      expect(repo.selectedBranchId, 'selected-id');
    },
  );
}
