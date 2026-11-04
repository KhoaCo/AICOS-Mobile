import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/widgets/billing/main_session_close_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'main_identity_repository_test.dart' show repository, authResponse;

void main() {
  for (final scenario in [
    'settled',
    'unpaid',
    'stale',
    'forbidden',
    'server conflict',
  ]) {
    test(
      'close session respects $scenario and authoritative server guard',
      () async {
        var posts = 0;
        final identity = repository(
          MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(
                role: scenario == 'forbidden' ? 'Barista' : 'Cashier',
              );
            }
            if (request.url.path.endsWith('/capabilities')) {
              return jsonResponse({
                'counterIdempotency': true,
                'counterTableSessions': true,
                'tableOrderFilter': true,
              });
            }
            if (request.url.path.endsWith('/sessions')) {
              expect(request.url.queryParameters['branchId'], 'branch-id');
              return jsonResponse(
                scenario == 'stale'
                    ? []
                    : [
                        {
                          'id': 'session-id',
                          'tableId': 'table-id',
                          'tableCode': 'S10',
                          'openedAtUtc': '2026-11-04T08:00:00Z',
                          'due': 0,
                        },
                      ],
              );
            }
            if (request.url.path.endsWith('/bill')) {
              return jsonResponse({'due': scenario == 'unpaid' ? 32000 : 0});
            }
            if (request.url.path.endsWith('/close')) {
              expect(request.method, 'POST');
              posts++;
              return scenario == 'server conflict'
                  ? jsonResponse({'errorCode': 'qr.session_unsettled'}, 409)
                  : http.Response('', 204);
            }
            return http.Response('', 404);
          }),
        );
        await identity.login('cashier', 'test-password');
        final future = MainOperationsRepository(
          identity,
        ).closeTableSession('session-id', 'branch-id');
        if (scenario == 'settled') {
          await future;
        } else {
          await expectLater(future, throwsA(isA<AuthenticationException>()));
        }
        expect(
          posts,
          ['settled', 'server conflict'].contains(scenario) ? 1 : 0,
        );
      },
    );
  }

  testWidgets('close requires confirmation and unpaid sessions stay disabled', (
    tester,
  ) async {
    var calls = 0;
    Future<void> show(int due) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MainSessionCloseButton(due: due, onClose: () async => calls++),
        ),
      ),
    );
    await show(32000);
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    await show(0);
    await tester.tap(find.text('Kết thúc phiên phục vụ'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Kết thúc phiên phục vụ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kết thúc phiên'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Đã kết thúc phiên phục vụ.'), findsOneWidget);
  });
}
