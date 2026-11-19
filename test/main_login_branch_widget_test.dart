import 'dart:async';

import 'package:aicos_mobile/screens/login_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_branch_login_test.dart' show jsonResponse;
import 'main_identity_repository_test.dart' show repository, authResponse;

const branch = {'id': 'branch-id', 'name': 'Hồ Con Rùa', 'status': 'Active'};

void main() {
  testWidgets('failed branch lookup can retry without demo fallback', (
    tester,
  ) async {
    var attempts = 0;
    final identity = repository(
      MockClient((_) async {
        attempts++;
        return attempts == 1 ? jsonResponse({}, 503) : jsonResponse([branch]);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(mainIdentity: identity),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Backend đang gặp sự cố. Vui lòng thử lại sau.'),
      findsOneWidget,
    );
    expect(find.text('Hồ Con Rùa (Q.3)'), findsNothing);
    await tester.ensureVisible(find.text('Tải lại chi nhánh'));
    await tester.tap(find.text('Tải lại chi nhánh'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Tải lại chi nhánh'), findsNothing);
    await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('Hồ Con Rùa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty database shows no active branches and does not sign in', (
    tester,
  ) async {
    final paths = <String>[];
    final identity = repository(
      MockClient((request) async {
        paths.add(request.url.path);
        return jsonResponse([]);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(mainIdentity: identity)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa có chi nhánh đang hoạt động.'), findsOneWidget);
    await tester.ensureVisible(find.text('Đăng nhập ca làm việc'));
    await tester.tap(find.text('Đăng nhập ca làm việc'));
    await tester.pumpAndSettle();
    expect(paths, ['/api/v1/identity/branches/active']);
    expect(identity.user, isNull);
  });

  testWidgets('wrong branch remains on login and revokes the issued session', (
    tester,
  ) async {
    var revoked = false;
    final identity = repository(
      MockClient((request) async {
        if (request.url.path.endsWith('/active')) {
          return jsonResponse([
            {'id': 'other', 'name': 'Chi nhánh khác', 'status': 'Active'},
          ]);
        }
        if (request.url.path.endsWith('/login')) return authResponse();
        if (request.url.path.endsWith('/logout')) revoked = true;
        return http.Response('', 204);
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(mainIdentity: identity),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chi nhánh khác').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'cashier');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.ensureVisible(find.text('Đăng nhập ca làm việc'));
    await tester.tap(find.text('Đăng nhập ca làm việc'));
    await tester.pumpAndSettle();
    expect(
      find.text('Tài khoản không được phân công tại chi nhánh đã chọn.'),
      findsOneWidget,
    );
    expect(identity.user, isNull);
    expect(revoked, isTrue);
  });

  testWidgets('late branch response does not update a disposed login screen', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    final identity = repository(MockClient((_) => pending.future));
    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(mainIdentity: identity)),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    pending.complete(jsonResponse([branch]));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
