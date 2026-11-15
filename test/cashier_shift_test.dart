import 'dart:convert';

import 'package:aicos_mobile/repositories/main_cashier_shift_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/screens/main_cashier_shift_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/cashier_shift_money_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_identity_repository_test.dart' show authResponse;

void cashierShiftErrorTests() {
  for (final code in [
    'cashier.open_shift_required',
    'cashier.shift_unavailable',
  ]) {
    test('Cash rejection $code explains the drawer requirement', () async {
      final client = MainBackendClient(
        baseUrl: Uri.parse('http://test.invalid'),
        client: MockClient((_) async => response({'errorCode': code}, 409)),
      );
      await expectLater(
        client.requestJson('POST', '/api/v1/payments/bills/test/payments/cash'),
        throwsA(
          isA<MainBackendException>().having(
            (e) => e.message,
            'localized message',
            contains('ca thu ngân'),
          ),
        ),
      );
    });
  }
}

http.Response response(Object body, [int code = 200]) => http.Response(
  jsonEncode(body),
  code,
  headers: {'content-type': 'application/json'},
);
Map<String, dynamic> shift() => {
  'id': 'shift-1',
  'code': 'CA-12345678',
  'branchId': 'branch-id',
  'cashierId': 'user-id',
  'status': 'OPEN',
  'version': 1,
  'openedAtUtc': '2026-11-14T06:00:00Z',
  'openingCash': 100000,
  'cashCollected': 50000,
  'expectedCash': 150000,
  'canClose': true,
  'transactions': 1,
};
Future<MainCashierShiftRepository> repository(
  Future<http.Response> Function(http.Request) handler, {
  String role = 'Cashier',
}) async {
  final identity = MainIdentityRepository(
    MainBackendClient(
      baseUrl: Uri.parse('https://gateway.example.test'),
      client: MockClient((r) async {
        if (r.url.path.endsWith('/login')) return authResponse(role: role);
        return handler(r);
      }),
    ),
  );
  await identity.login('cashier', 'test-only');
  return MainCashierShiftRepository(identity, 'branch-id');
}

void main() {
  cashierShiftErrorTests();
  test(
    'ambiguous open retries exact key/body and cannot create a second command',
    () async {
      final writes = <http.Request>[];
      final repo = await repository((r) async {
        writes.add(r);
        return writes.length == 1 ? response({}, 500) : response(shift());
      });
      await expectLater(repo.open(100000, 'Test'), throwsException);
      expect(repo.uncertain, isTrue);
      expect(() => repo.open(0, ''), throwsException);
      await repo.retry();
      expect(writes.length, 2);
      expect(writes[0].body, writes[1].body);
      expect(
        writes[0].headers['Idempotency-Key'],
        writes[1].headers['Idempotency-Key'],
      );
      expect(repo.uncertain, isFalse);
    },
  );
  test(
    'foreign branch and Server role cannot expose cash shift state',
    () async {
      final repo = await repository(
        (r) async => response([
          {...shift(), 'branchId': 'other'},
        ]),
      );
      await expectLater(repo.shifts(), throwsFormatException);
      await expectLater(
        repository(
          (r) async => throw StateError('must not request'),
          role: 'Server',
        ),
        throwsException,
      );
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'cash shift money form validates count and difference at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(
                size: Size(width, 850),
                textScaler: const TextScaler.linear(1.3),
              ),
              child: const Scaffold(
                body: CashierShiftMoneyForm(closing: true, expected: 150000),
              ),
            ),
          ),
        );
        final button = find.widgetWithText(FilledButton, 'XÁC NHẬN KẾT CA');
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.enterText(find.byType(TextField).first, '149000');
        await tester.pump();
        expect(find.text('Thiếu: 1.000đ'), findsOneWidget);
        await tester.ensureVisible(find.byType(Checkbox));
        await tester.tap(find.byType(Checkbox));
        await tester.pump();
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.enterText(
          find.byType(TextField).last,
          'Đã kiểm đếm thiếu tiền',
        );
        await tester.pump();
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('money shift screen is read-only until open at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = await repository((r) async {
        expect(r.method, 'GET');
        return response([]);
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainCashierShiftScreen(
            repository: repo,
            branchName: 'AICOS Tầng trệt',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chưa có ca thu ngân đang mở'), findsOneWidget);
      expect(find.text('Mở ca'), findsOneWidget);
      expect(find.textContaining('Chấm công'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
