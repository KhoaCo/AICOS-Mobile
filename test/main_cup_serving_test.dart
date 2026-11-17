import 'dart:convert';

import 'package:aicos_mobile/models/main_cup_serving.dart';
import 'package:aicos_mobile/models/main_identity.dart';
import 'package:aicos_mobile/repositories/main_cup_serving_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/widgets/serving/main_cup_card.dart';
import 'package:aicos_mobile/widgets/serving/main_cup_serving_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_identity_repository_test.dart' show authResponse;

Map<String, dynamic> snapshot({String state = 'Available', String? hold}) => {
  'serverTimeUtc': '2026-11-07T12:00:00Z',
  'recoveryHoldReason': hold,
  'leasePolicyApproved': true,
  'eligibleForBar': true,
  'cups': [
    {
      'cup': {
        'id': 'cup-1',
        'orderCupIndex': 1,
        'version': 2,
        'preparationCycle': 1,
        'preparation': 'Ready',
        'service': state,
      },
      'claim': state == 'Reserved'
          ? {
              'id': 'claim-1',
              'ownerUserId': 'other-staff',
              'fence': 1,
              'leaseExpiresAtUtc': '2026-11-07T11:59:00Z',
            }
          : null,
    },
  ],
};

void main() {
  test(
    'stale destination fails once with Vietnamese text and no raw body',
    () async {
      var requests = 0;
      final client = MainBackendClient(
        baseUrl: Uri.parse('https://test.invalid'),
        client: MockClient((_) async {
          requests++;
          return http.Response(
            jsonEncode({
              'errorCode': 'transfer.route_stale',
              'detail': 'private server diagnostic',
            }),
            409,
          );
        }),
      );
      await expectLater(
        client.requestJson('POST', '/api/v1/kitchen/cups/cup-1/start'),
        throwsA(
          isA<MainBackendException>().having(
            (error) => error.message,
            'localized message',
            allOf(
              contains('Bàn nhận món đã thay đổi'),
              isNot(contains('private')),
            ),
          ),
        ),
      );
      expect(requests, 1);
    },
  );

  testWidgets('transfer destination is visible and reserved cup cannot act', (
    tester,
  ) async {
    final json = snapshot();
    (json['cups'] as List).single['route'] = {
      'currentTableCode': 'B02',
      'routeVersion': 2,
      'transferOperationId': 'pending-transfer',
    };
    final data = MainCupSnapshot.fromJson(json);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MainCupCard(
            cup: data.cups.single,
            snapshot: data,
            disabled: false,
            user: const MainIdentity(
              id: 'staff-1',
              fullName: 'Thùy Linh',
              email: 'test@example.test',
              role: 'Cashier',
              tenantId: 'tenant',
              branchId: 'branch',
              mustChangePassword: false,
            ),
            onAction: (_) => fail('Reserved cup must not mutate'),
          ),
        ),
      ),
    );
    expect(find.text('Giao tại bàn: B02'), findsOneWidget);
    expect(
      find.text('Đang chuyển món. Chờ xác nhận bàn đích.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Nhận ly'),
          )
          .onPressed,
      isNull,
    );
    final intent = MainCupIntent(
      data.cups.single,
      'claim',
      'route-key',
      actorId: 'staff-1',
    );
    expect(intent.body['expectedRouteVersion'], 2);
    expect(tester.takeException(), isNull);
  });

  test('cup owners use the existing scoped staff display-name API', () async {
    final identity = MainIdentityRepository(
      MainBackendClient(
        baseUrl: Uri.parse('https://test.invalid'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            return authResponse(role: 'Cashier');
          }
          if (request.url.path.endsWith('/staff/display-names')) {
            expect(request.url.queryParameters['ids'], 'other-staff');
            return http.Response(
              jsonEncode([
                {'id': 'other-staff', 'fullName': 'Thùy Linh'},
              ]),
              200,
            );
          }
          return http.Response(jsonEncode(snapshot(state: 'Reserved')), 200);
        }),
      ),
    );
    await identity.login('cashier', 'secret');
    final data = await MainCupServingRepository(identity).load('order-1');
    expect(data.ownerNames['other-staff'], 'Thùy Linh');
  });

  test(
    'pending intent cannot be retried by a different signed-in actor',
    () async {
      var calls = 0;
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://test.invalid'),
          client: MockClient((request) async {
            calls++;
            return authResponse(role: 'Cashier');
          }),
        ),
      );
      await identity.login('cashier', 'secret');
      final intent = MainCupIntent(
        MainCupSnapshot.fromJson(snapshot()).cups.single,
        'claim',
        'old-key',
        actorId: '${identity.user!.id}-other',
      );
      await expectLater(
        MainCupServingRepository(identity).execute(intent),
        throwsException,
      );
      expect(calls, 1); // login only, no mutation
    },
  );

  test(
    'overdue custody remains owned; replay intent preserves expected state',
    () {
      final data = MainCupSnapshot.fromJson(snapshot(state: 'Reserved'));
      final cup = data.cups.single;
      expect(cup.owner, 'other-staff');
      expect(cup.overdue(data.serverTime), isTrue);
      final intent = MainCupIntent(
        cup,
        'pickup',
        'stable-key',
        actorId: 'staff',
      );
      expect(intent.body['expectedVersion'], 2);
      expect(intent.body['fence'], 1);
      expect(() => intent.body['expectedVersion'] = 3, throwsUnsupportedError);
    },
  );

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('held card disables actions without overflow at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final data = MainCupSnapshot.fromJson(snapshot(hold: 'review'));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MainCupCard(
                cup: data.cups.single,
                snapshot: data,
                disabled: false,
                user: const MainIdentity(
                  id: 'staff-1',
                  fullName: 'Thùy Linh',
                  email: 'test@example.test',
                  role: 'Cashier',
                  tenantId: 'tenant',
                  branchId: 'branch',
                  mustChangePassword: false,
                ),
                onAction: (_) => fail('Held cup must not mutate'),
              ),
            ),
          ),
        ),
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Nhận ly'),
            )
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'uncertain network result retries exact key/payload only after staff action',
    (tester) async {
      final posts = <http.Request>[];
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://test.invalid'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'Cashier');
            }
            if (request.method == 'GET') {
              return http.Response(jsonEncode(snapshot()), 200);
            }
            posts.add(request);
            if (posts.length == 1) throw http.ClientException('offline');
            return http.Response('{}', 200);
          }),
        ),
      );
      await identity.login('cashier', 'secret');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MainCupServingPanel(
                orderId: 'order-1',
                repository: MainCupServingRepository(identity),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhận ly'));
      await tester.pumpAndSettle();
      expect(posts.length, 1);
      expect(find.text('Thử lại yêu cầu cũ'), findsOneWidget);
      await tester.tap(find.text('Thử lại yêu cầu cũ'));
      await tester.pumpAndSettle();
      expect(posts.length, 2);
      expect(
        posts[0].headers['Idempotency-Key'],
        posts[1].headers['Idempotency-Key'],
      );
      expect(posts[0].body, posts[1].body);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
