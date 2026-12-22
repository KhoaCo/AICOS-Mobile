import 'dart:convert';

import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_layout.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _branchId = 'branch-q1';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _auth(
  String role, {
  bool mustChangePassword = false,
  String? branchId = _branchId,
}) => _json({
  'accessToken': 'test-access',
  'refreshToken': 'test-refresh',
  'tokenType': 'Bearer',
  'accessTokenExpiresAtUtc': DateTime.now()
      .toUtc()
      .add(const Duration(minutes: 15))
      .toIso8601String(),
  'user': {
    'id': 'user-1',
    'fullName': 'Nhân viên thử',
    'email': 'staff@example.test',
    'role': role,
    'tenantId': 'tenant-1',
    'branchId': role == 'BrandAdmin' ? null : branchId,
    'mustChangePassword': mustChangePassword,
  },
});

MainDesktopAuth _main(
  String role, {
  List<String>? log,
  bool loginFails = false,
  bool mustChangePassword = false,
  List<Map<String, dynamic>>? changeBodies,
  bool changeRefused = false,
  List<http.Request>? branchReads,
  bool brandsFail = false,
  String? assignedBranch = _branchId,
}) {
  var mustChange = mustChangePassword;
  final client = MockClient((request) async {
    log?.add('${request.method} ${request.url.path}');
    final path = request.url.path;
    if (path.endsWith('/branches/active')) {
      branchReads?.add(request);
      // Signed in: the branches of the account's own brand (three here); anonymous: the configured brand's.
      if (request.headers['Authorization'] != null) {
        return _json([
          {'id': 'branch-q3', 'name': 'Quận 3', 'status': 'Active'},
          {'id': _branchId, 'name': 'Nguyễn Huệ', 'status': 'Active'},
          {'id': 'branch-td', 'name': 'Thủ Đức', 'status': 'Active'},
        ]);
      }
      return _json([
        {'id': _branchId, 'name': 'Nguyễn Huệ', 'status': 'Active'},
      ]);
    }
    if (path.endsWith('/auth/login')) {
      return loginFails
          ? _json({'errorCode': 'invalid'}, 401)
          : _auth(
              role,
              mustChangePassword: mustChange,
              branchId: assignedBranch,
            );
    }
    if (path.endsWith('/auth/change-password')) {
      changeBodies?.add(jsonDecode(request.body) as Map<String, dynamic>);
      if (changeRefused) return _json({'errorCode': 'validation'}, 400);
      mustChange = false;
      return http.Response('', 204);
    }
    if (path.endsWith('/auth/logout')) return http.Response('{}', 200);
    if (path.endsWith('/public/brands')) {
      if (brandsFail) return http.Response('{}', 503);
      return _json([
        {'id': 'tenant-2', 'code': 'other', 'name': 'Quán khác'},
        {
          'id': 'tenant-1',
          'code': 'caphenha',
          'name': 'Cà phê Nhà',
          'logoUrl':
              'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        },
      ]);
    }
    if (path.contains('/branches/')) {
      return _json({'id': _branchId, 'name': 'Nguyễn Huệ', 'status': 'Active'});
    }
    return http.Response('{}', 404);
  });
  return MainDesktopAuth(
    MainIdentityRepository(
      MainBackendClient(
        baseUrl: Uri.parse('http://gateway.test'),
        client: client,
      ),
    ),
    tenantCode: 'tenant-code',
  );
}

void main() {
  group('Demo sign-in and workspaces', () {
    const gateway = DemoDesktopAuth();

    Future<DesktopUser> signIn(String account, [String password = '123456']) =>
        gateway.signIn(
          account: account,
          password: password,
          branchId: 'demo-q1',
        );

    test('a cashier gets only the Cashier workspace', () async {
      final user = await signIn('NV1024');
      expect(user.orderedWorkspaces, [DesktopWorkspace.cashier]);
      expect(user.can(DesktopWorkspace.barista), isFalse);
      expect(user.branchName, 'AICOS Quận 1');
    });

    test(
      'CapheNha email aliases match the POS codes (sync with web)',
      () async {
        final byEmail = await signIn('cashier@caphenha.local', 'Brand@12345');
        expect(byEmail.orderedWorkspaces, [DesktopWorkspace.cashier]);
        final barista = await signIn('barista@caphenha.local', 'Brand@12345');
        expect(barista.orderedWorkspaces, [DesktopWorkspace.barista]);
        final manager = await signIn('manager@caphenha.local');
        expect(manager.orderedWorkspaces, [
          DesktopWorkspace.cashier,
          DesktopWorkspace.barista,
        ]);
      },
    );

    test('a barista gets only the Barista workspace', () async {
      final user = await signIn('pc3001');
      expect(user.orderedWorkspaces, [DesktopWorkspace.barista]);
    });

    test('a manager gets both, in a fixed order', () async {
      final user = await signIn('QL0001');
      expect(user.orderedWorkspaces, [
        DesktopWorkspace.cashier,
        DesktopWorkspace.barista,
      ]);
    });

    test('a waiter account is refused: table service stays on the phone', () {
      expect(
        signIn('NV2048'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('điện thoại'),
          ),
        ),
      );
    });

    test('a wrong password and an unknown branch are refused', () async {
      await expectLater(signIn('NV1024', 'sai'), throwsA(isA<Exception>()));
      await expectLater(
        gateway.signIn(account: 'NV1024', password: '123456', branchId: 'x'),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('Session', () {
    test(
      'signing in selects the first allowed workspace; a forbidden one cannot be opened',
      () async {
        final session = DesktopSession(const DemoDesktopAuth());
        expect(
          await session.signIn(
            account: 'NV1024',
            password: '123456',
            branchId: 'demo-q3',
          ),
          isTrue,
        );
        expect(session.workspace, DesktopWorkspace.cashier);
        expect(session.select(DesktopWorkspace.barista), isFalse);
        expect(session.workspace, DesktopWorkspace.cashier);
      },
    );

    test('a failed sign-in keeps the user out and shows the reason', () async {
      final session = DesktopSession(const DemoDesktopAuth());
      expect(
        await session.signIn(
          account: 'NV1024',
          password: 'sai',
          branchId: 'demo-q3',
        ),
        isFalse,
      );
      expect(session.signedIn, isFalse);
      expect(session.error, 'Sai tài khoản hoặc mật khẩu.');
    });

    test('a branch must be chosen', () async {
      final session = DesktopSession(const DemoDesktopAuth());
      expect(
        await session.signIn(
          account: 'NV1024',
          password: '123456',
          branchId: null,
        ),
        isFalse,
      );
      expect(session.error, 'Chọn chi nhánh làm việc.');
    });

    test('a double click sends one sign-in request', () async {
      final log = <String>[];
      final session = DesktopSession(_main('Cashier', log: log));
      await session.loadBranches();
      final first = session.signIn(
        account: 'a',
        password: 'b',
        branchId: _branchId,
      );
      final second = session.signIn(
        account: 'a',
        password: 'b',
        branchId: _branchId,
      );
      expect(await second, isFalse);
      expect(await first, isTrue);
      expect(log.where((l) => l.endsWith('/auth/login')), hasLength(1));
    });

    test('sign-out forgets the user and revokes the token', () async {
      final log = <String>[];
      final session = DesktopSession(_main('Cashier', log: log));
      await session.signIn(account: 'a', password: 'b', branchId: _branchId);
      await session.signOut();
      expect(session.user, isNull);
      expect(session.workspace, isNull);
      expect(log, contains('POST /api/v1/identity/auth/logout'));
    });

    test('an expired session goes back to sign-in with a reason', () async {
      final session = DesktopSession(const DemoDesktopAuth());
      await session.signIn(
        account: 'NV1024',
        password: '123456',
        branchId: 'demo-q1',
      );
      session.expire();
      expect(session.user, isNull);
      expect(session.error, contains('hết hạn'));
    });
  });

  group('Main API sign-in', () {
    test('workspaces follow the role the hệ thống returned', () async {
      final expected = {
        'Cashier': [DesktopWorkspace.cashier],
        'Barista': [DesktopWorkspace.barista],
        'BranchManager': [DesktopWorkspace.cashier, DesktopWorkspace.barista],
      };
      for (final entry in expected.entries) {
        final auth = _main(entry.key);
        await auth.branches();
        final user = await auth.signIn(
          account: 'a',
          password: 'b',
          branchId: _branchId,
        );
        expect(user.orderedWorkspaces, entry.value, reason: entry.key);
        expect(user.branchName, 'Nguyễn Huệ');
        expect(auth.isDemo, isFalse);
      }
    });

    test(
      'a role the desktop does not know is refused and the token revoked',
      () async {
        final log = <String>[];
        final auth = _main('Customer', log: log);
        await expectLater(
          auth.signIn(account: 'a', password: 'b', branchId: _branchId),
          throwsA(isA<Exception>()),
        );
        expect(log, contains('POST /api/v1/identity/auth/logout'));
      },
    );

    test(
      'an account that must change its password is refused at sign-in, with the reason, and the token revoked',
      () async {
        for (final role in ['Cashier', 'Barista', 'BranchManager']) {
          final log = <String>[];
          final session = DesktopSession(
            _main(role, log: log, mustChangePassword: true),
          );
          await session.loadBranches();
          // Step one: the credentials alone.
          expect(
            await session.beginSignIn(account: 'a', password: 'b'),
            isFalse,
            reason: role,
          );
          // The sign-in screen is asked to collect the new password.
          expect(session.changingPassword, isTrue, reason: role);
          expect(session.error, isNull);
          expect(session.signedIn, isFalse);
          expect(log, contains('POST /api/v1/identity/auth/logout'));
          // Step two with a branch chosen: the same refusal.
          log.clear();
          expect(
            await session.signIn(
              account: 'a',
              password: 'b',
              branchId: _branchId,
            ),
            isFalse,
            reason: role,
          );
          expect(session.changingPassword, isTrue, reason: role);
          expect(session.signedIn, isFalse);
          expect(log, contains('POST /api/v1/identity/auth/logout'));
        }
      },
    );

    test(
      'a new password is set with the one the account signed in with, the token is revoked, and the account then signs in',
      () async {
        final log = <String>[];
        final bodies = <Map<String, dynamic>>[];
        final session = DesktopSession(
          _main(
            'Cashier',
            log: log,
            mustChangePassword: true,
            changeBodies: bodies,
          ),
        );
        await session.loadBranches();
        expect(
          await session.beginSignIn(account: 'a', password: 'Temp1234'),
          isFalse,
        );
        expect(session.changingPassword, isTrue);

        log.clear();
        expect(await session.changePassword('Newpass123'), isTrue);
        expect(bodies, [
          {
            'currentPassword': 'Temp1234',
            'newPassword': 'Newpass123',
            'confirmNewPassword': 'Newpass123',
          },
        ]);
        // Signed in to change it, revoked after, then the normal sign-in with the new password.
        expect(log.first, 'POST /api/v1/identity/auth/login');
        expect(log, contains('POST /api/v1/identity/auth/change-password'));
        expect(log, contains('POST /api/v1/identity/auth/logout'));
        expect(session.changingPassword, isFalse);
        expect(session.error, isNull);
        expect(session.signedIn, isTrue);
      },
    );

    test(
      'a refused new password keeps the form open with the reason and signs nothing in',
      () async {
        final session = DesktopSession(
          _main('Cashier', mustChangePassword: true, changeRefused: true),
        );
        await session.loadBranches();
        await session.beginSignIn(account: 'a', password: 'Temp1234');
        expect(await session.changePassword('Newpass123'), isFalse);
        expect(session.changingPassword, isTrue);
        expect(session.error, isNotNull);
        expect(session.signedIn, isFalse);
      },
    );

    test(
      'after the credentials the branches come from the account (its brand, by token) and an assigned account goes straight to its branch',
      () async {
        final reads = <http.Request>[];
        final session = DesktopSession(_main('Cashier', branchReads: reads));
        expect(await session.beginSignIn(account: 'a', password: 'b'), isTrue);
        // Only its own branch, so no picker: straight in.
        expect(session.selectingBranch, isFalse);
        expect(session.signedIn, isTrue);
        expect(session.user!.branchId, _branchId);
        expect(session.user!.branchName, 'Nguyễn Huệ');
        final signedRead = reads.last;
        expect(signedRead.headers['Authorization'], 'Bearer test-access');
        expect(signedRead.url.queryParameters, isNot(contains('tenantCode')));
      },
    );

    test(
      'a brand admin (no branch of its own) picks among all branches of its own brand',
      () async {
        final session = DesktopSession(_main('BrandAdmin'));
        expect(await session.beginSignIn(account: 'a', password: 'b'), isTrue);
        expect(session.selectingBranch, isTrue);
        expect(session.branches.map((b) => b.id), [
          'branch-q3',
          _branchId,
          'branch-td',
        ]);
      },
    );

    test(
      'an account whose branch is not active is told so and signed out',
      () async {
        final log = <String>[];
        final session = DesktopSession(
          _main('Barista', log: log, assignedBranch: 'branch-closed'),
        );
        expect(await session.beginSignIn(account: 'a', password: 'b'), isFalse);
        expect(session.error, contains('ngừng hoạt động'));
        expect(session.signedIn, isFalse);
        expect(log, contains('POST /api/v1/identity/auth/logout'));
      },
    );

    test(
      'the account signs in with the name and logo of its own brand, as the website shows them',
      () async {
        final session = DesktopSession(_main('Cashier'));
        expect(await session.beginSignIn(account: 'a', password: 'b'), isTrue);
        expect(session.user!.brand!.name, 'Cà phê Nhà');
        expect(session.user!.brand!.logo, startsWith('data:image/png;base64,'));
      },
    );

    test('a brand that cannot be read never stops the sign-in', () async {
      final session = DesktopSession(_main('Cashier', brandsFail: true));
      expect(await session.beginSignIn(account: 'a', password: 'b'), isTrue);
      expect(session.signedIn, isTrue);
      expect(session.user!.brand, isNull);
    });

    test(
      'leaving the change-password form goes back to the credentials',
      () async {
        final session = DesktopSession(
          _main('Cashier', mustChangePassword: true),
        );
        await session.loadBranches();
        await session.beginSignIn(account: 'a', password: 'Temp1234');
        session.cancelPasswordChange();
        expect(session.changingPassword, isFalse);
        expect(session.error, isNull);
      },
    );

    test(
      'a refused login shows an error and never becomes a Demo session',
      () async {
        final session = DesktopSession(_main('Cashier', loginFails: true));
        expect(
          await session.signIn(
            account: 'a',
            password: 'b',
            branchId: _branchId,
          ),
          isFalse,
        );
        expect(session.signedIn, isFalse);
        expect(session.error, isNotNull);
      },
    );

    test('an unreachable server is reported as such', () async {
      final session = DesktopSession(
        MainDesktopAuth(
          MainIdentityRepository(
            MainBackendClient(
              baseUrl: Uri.parse('http://gateway.test'),
              client: MockClient(
                (_) async => throw http.ClientException('down'),
              ),
            ),
          ),
        ),
      );
      await session.loadBranches();
      expect(session.branchError, isNotNull);
      expect(
        await session.signIn(account: 'a', password: 'b', branchId: 'x'),
        isFalse,
      );
      expect(session.error, contains('máy chủ'));
    });
  });

  group('Window classes', () {
    test('thresholds follow the plan: 960 and 1280', () {
      expect(DesktopSize.ofWidth(640), DesktopSize.compact);
      expect(DesktopSize.ofWidth(959.9), DesktopSize.compact);
      expect(DesktopSize.ofWidth(960), DesktopSize.medium);
      expect(DesktopSize.ofWidth(1024), DesktopSize.medium);
      expect(DesktopSize.ofWidth(1279.9), DesktopSize.medium);
      expect(DesktopSize.ofWidth(1280), DesktopSize.wide);
      expect(DesktopSize.ofWidth(1920), DesktopSize.wide);
    });
  });
}
