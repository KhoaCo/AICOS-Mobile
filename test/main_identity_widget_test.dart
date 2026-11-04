import 'dart:convert';

import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/screens/login_screen.dart';
import 'package:aicos_mobile/screens/main_backend_account_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_identity_repository_test.dart' show authResponse, userJson;

void main() {
  testWidgets('online login responsive, real me, logout; no demo credentials', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final calls = <String>[];
    final identity = MainIdentityRepository(
      MainBackendClient(
        baseUrl: Uri.parse('https://gateway.example.test'),
        client: MockClient((request) async {
          calls.add(request.url.path);
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.endsWith('/me')) {
            return http.Response(
              jsonEncode(userJson()),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('', 204);
        }),
      ),
    );
    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: LoginScreen(mainIdentity: identity),
          routes: {
            '/home': (_) => MainBackendAccountScreen(identity: identity),
            '/login': (_) => LoginScreen(mainIdentity: identity),
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Thu ngân: NV1024'), findsNothing);
      expect(find.text('Chi nhánh làm việc'), findsNothing);
      expect(find.text('Ghi nhớ ca này'), findsNothing);
    }
    await tester.enterText(find.byType(TextFormField).at(0), 'cashier');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.ensureVisible(find.text('Đăng nhập ca làm việc'));
    await tester.tap(find.text('Đăng nhập ca làm việc'));
    await tester.pumpAndSettle();
    expect(find.text('Thu ngân thử nghiệm'), findsOneWidget);
    expect(find.text('Thu ngân'), findsOneWidget);
    expect(find.text('Xem giỏ hàng'), findsNothing);
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();
    expect(identity.user, isNull);
    expect(calls, [
      '/api/v1/identity/auth/login',
      '/api/v1/identity/auth/me',
      '/api/v1/identity/auth/logout',
    ]);
    expect(tester.takeException(), isNull);
  });
}
