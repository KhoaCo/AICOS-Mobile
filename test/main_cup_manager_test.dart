import 'dart:convert';

import 'package:aicos_mobile/models/main_cup_serving.dart';
import 'package:aicos_mobile/models/main_identity.dart';
import 'package:aicos_mobile/repositories/main_cup_serving_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/widgets/serving/main_cup_card.dart';
import 'package:aicos_mobile/widgets/serving/main_cup_resolution_sheet.dart';
import 'package:aicos_mobile/widgets/serving/main_cup_serving_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_identity_repository_test.dart' show authResponse;

const _server = '2026-11-07T12:00:00Z';

/// One cup held by `owner`; `leaseEnds` decides whether the custody is still valid at the server time above.
Map<String, dynamic> snapshotJson({
  String service = 'Carrying',
  String leaseEnds = '2026-11-07T12:03:00Z',
  String owner = 'staff-1',
  String? hold,
}) => {
  'serverTimeUtc': _server,
  'recoveryHoldReason': hold,
  'leasePolicyApproved': true,
  'eligibleForBar': true,
  'cups': [
    {
      'cup': {
        'id': 'cup-1',
        'orderCupIndex': 1,
        'version': 4,
        'preparationCycle': 1,
        'preparation': 'Ready',
        'service': service,
      },
      'claim': {
        'id': 'claim-1',
        'ownerUserId': owner,
        'fence': 2,
        'leaseExpiresAtUtc': leaseEnds,
      },
    },
  ],
};

MainIdentity user(String role, {String id = 'staff-1'}) => MainIdentity(
  id: id,
  fullName: 'Thùy Linh',
  email: 'test@example.test',
  role: role,
  tenantId: 'tenant',
  branchId: 'branch',
  mustChangePassword: false,
);

Future<void> pumpCard(
  WidgetTester tester,
  MainCupSnapshot data,
  MainIdentity who, {
  ValueChanged<String>? onAction,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: MainCupCard(
          cup: data.cups.single,
          snapshot: data,
          disabled: false,
          user: who,
          onAction: onAction ?? (_) {},
        ),
      ),
    ),
  ),
);

void main() {
  group('model', () {
    test(
      'seconds left count down to zero and only exist while someone holds the cup',
      () {
        final held = MainCupSnapshot.fromJson(snapshotJson());
        expect(held.cups.single.secondsLeft(held.serverTime), 180);
        final expired = MainCupSnapshot.fromJson(
          snapshotJson(leaseEnds: '2026-11-07T11:59:00Z'),
        );
        expect(expired.cups.single.secondsLeft(expired.serverTime), 0);
        final waiting = MainCupSnapshot.fromJson(
          snapshotJson(service: 'Waiting'),
        );
        expect(waiting.cups.single.secondsLeft(waiting.serverTime), isNull);
      },
    );

    test('a cup needs a manager when it is in review or its lease ran out', () {
      final valid = MainCupSnapshot.fromJson(snapshotJson());
      expect(valid.cups.single.needsManager(valid.serverTime), isFalse);
      final expired = MainCupSnapshot.fromJson(
        snapshotJson(leaseEnds: '2026-11-07T11:59:00Z'),
      );
      expect(expired.cups.single.needsManager(expired.serverTime), isTrue);
      final review = MainCupSnapshot.fromJson(snapshotJson(service: 'Review'));
      expect(review.cups.single.needsManager(review.serverTime), isTrue);
    });

    test('only managers are managers', () {
      expect(user('BranchManager').isManager, isTrue);
      expect(user('BrandAdmin').isManager, isTrue);
      expect(user('Cashier').isManager, isFalse);
      expect(user('Barista').isManager, isFalse);
    });
  });

  group('card', () {
    testWidgets('the owner sees a countdown and may renew while carrying', (
      tester,
    ) async {
      final data = MainCupSnapshot.fromJson(snapshotJson());
      final seen = <String>[];
      await pumpCard(tester, data, user('Cashier'), onAction: seen.add);
      expect(find.text('Còn 3 phút 0 giây để giữ ly.'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Gia hạn'));
      expect(seen, ['renew']);
    });

    testWidgets('the last minute is called out and renewing is emphasised', (
      tester,
    ) async {
      final data = MainCupSnapshot.fromJson(
        snapshotJson(leaseEnds: '2026-11-07T12:00:40Z'),
      );
      await pumpCard(tester, data, user('Cashier'));
      expect(find.textContaining('Sắp hết hạn: còn 40 giây'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Gia hạn'), findsOneWidget);
    });

    testWidgets(
      'an expired custody cannot be renewed and a cashier is sent to a manager',
      (tester) async {
        final data = MainCupSnapshot.fromJson(
          snapshotJson(leaseEnds: '2026-11-07T11:59:00Z'),
        );
        await pumpCard(tester, data, user('Cashier'));
        expect(find.textContaining('liên hệ quản lý'), findsOneWidget);
        expect(find.byKey(const ValueKey('cup-manage')), findsNothing);
        expect(
          tester
              .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'Gia hạn'),
              )
              .onPressed,
          isNull,
        );
      },
    );

    testWidgets(
      'a manager gets the resolve button for an overdue cup, not for a valid one',
      (tester) async {
        final overdue = MainCupSnapshot.fromJson(
          snapshotJson(leaseEnds: '2026-11-07T11:59:00Z'),
        );
        final seen = <String>[];
        await pumpCard(
          tester,
          overdue,
          user('BranchManager', id: 'manager-1'),
          onAction: seen.add,
        );
        await tester.tap(find.byKey(const ValueKey('cup-manage')));
        expect(seen, ['manage']);
        final valid = MainCupSnapshot.fromJson(snapshotJson());
        await pumpCard(tester, valid, user('BranchManager', id: 'manager-1'));
        expect(find.byKey(const ValueKey('cup-manage')), findsNothing);
      },
    );

    testWidgets('a held ticket hides the manager button', (tester) async {
      final data = MainCupSnapshot.fromJson(
        snapshotJson(leaseEnds: '2026-11-07T11:59:00Z', hold: 'review'),
      );
      await pumpCard(tester, data, user('BranchManager', id: 'manager-1'));
      expect(find.byKey(const ValueKey('cup-manage')), findsNothing);
    });
  });

  group('sheet', () {
    Future<CupResolution?> open(
      WidgetTester tester,
      Future<void> Function() interact,
    ) async {
      CupResolution? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async =>
                    result = await showModalBottomSheet<CupResolution>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) =>
                          const MainCupResolutionSheet(cupLabel: 'ly 1'),
                    ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await interact();
      await tester.pumpAndSettle();
      return result;
    }

    FilledButton submit(WidgetTester tester) => tester.widget<FilledButton>(
      find.byKey(const ValueKey('cup-resolution-submit')),
    );

    testWidgets(
      'submit stays disabled until evidence and a long enough reason are chosen',
      (tester) async {
        await open(tester, () async {
          expect(submit(tester).onPressed, isNull);
          await tester.tap(
            find.byKey(const ValueKey('cup-evidence-CustomerConfirmed')),
          );
          await tester.pump();
          expect(submit(tester).onPressed, isNull); // no reason yet
          await tester.enterText(
            find.byKey(const ValueKey('cup-resolution-reason')),
            'abc',
          );
          await tester.pump();
          expect(submit(tester).onPressed, isNull); // too short
          await tester.enterText(
            find.byKey(const ValueKey('cup-resolution-reason')),
            'Khách xác nhận',
          );
          await tester.pump();
          expect(submit(tester).onPressed, isNotNull);
        });
      },
    );

    testWidgets('"served" offers only evidence that someone saw it served', (
      tester,
    ) async {
      await open(tester, () async {
        expect(
          find.byKey(const ValueKey('cup-evidence-SeenServed')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('cup-evidence-CustomerConfirmed')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('cup-evidence-Unknown')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('cup-evidence-LostOrSpilled')),
          findsNothing,
        );
      });
    });

    testWidgets(
      'switching to "pha lại" changes the evidence list and clears the old choice',
      (tester) async {
        await open(tester, () async {
          await tester.tap(
            find.byKey(const ValueKey('cup-evidence-SeenServed')),
          );
          await tester.enterText(
            find.byKey(const ValueKey('cup-resolution-reason')),
            'Ly đã được giao',
          );
          await tester.pump();
          expect(submit(tester).onPressed, isNotNull);
          await tester.tap(find.text('Pha lại'));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('cup-evidence-Unknown')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('cup-evidence-SeenServed')),
            findsNothing,
          );
          expect(
            submit(tester).onPressed,
            isNull,
          ); // the old evidence no longer applies
        });
      },
    );

    testWidgets(
      'a completed choice returns the action, the evidence and the trimmed reason',
      (tester) async {
        final result = await open(tester, () async {
          await tester.tap(find.text('Pha lại'));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('cup-evidence-Unknown')));
          await tester.enterText(
            find.byKey(const ValueKey('cup-resolution-reason')),
            '  Không thấy ly, pha lại  ',
          );
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('cup-resolution-submit')));
        });
        expect(result?.action, 'reprepare');
        expect(result?.evidence, 'Unknown');
        expect(result?.reason, 'Không thấy ly, pha lại');
      },
    );
  });

  group('intent', () {
    test('reason and evidence travel only on a manager resolution', () {
      final cup = MainCupSnapshot.fromJson(snapshotJson()).cups.single;
      final plain = MainCupIntent(cup, 'renew', 'k1', actorId: 'staff-1');
      expect(plain.body.containsKey('reason'), isFalse);
      expect(plain.body.containsKey('evidence'), isFalse);
      final resolved = MainCupIntent(
        cup,
        'resolve',
        'k2',
        actorId: 'staff-1',
        reason: '  Khách xác nhận  ',
        evidence: 'CustomerConfirmed',
      );
      expect(resolved.body['reason'], 'Khách xác nhận');
      expect(resolved.body['evidence'], 'CustomerConfirmed');
      expect(resolved.body['claimId'], 'claim-1');
      expect(resolved.body['fence'], 2);
    });
  });

  testWidgets(
    'a manager resolves an overdue cup end to end with one keyed command',
    (tester) async {
      final posts = <http.Request>[];
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://test.invalid'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'BranchManager');
            }
            if (request.url.path.endsWith('/staff/display-names')) {
              return http.Response(
                jsonEncode([
                  {'id': 'staff-1', 'fullName': 'Thùy Linh'},
                ]),
                200,
              );
            }
            if (request.method == 'GET') {
              return http.Response(
                jsonEncode(snapshotJson(leaseEnds: '2026-11-07T11:59:00Z')),
                200,
              );
            }
            posts.add(request);
            return http.Response('{}', 200);
          }),
        ),
      );
      await identity.login('manager', 'secret');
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
      await tester.tap(find.byKey(const ValueKey('cup-manage')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('cup-evidence-CustomerConfirmed')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('cup-resolution-reason')),
        'Khách xác nhận đã nhận ly',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('cup-resolution-submit')));
      await tester.pumpAndSettle();
      expect(posts, hasLength(1));
      expect(posts.single.url.path, '/api/v1/kitchen/cups/cup-1/resolve');
      expect(posts.single.headers['Idempotency-Key'], isNotEmpty);
      final body = jsonDecode(posts.single.body) as Map<String, dynamic>;
      expect(body['evidence'], 'CustomerConfirmed');
      expect(body['reason'], 'Khách xác nhận đã nhận ly');
      expect(body['expectedVersion'], 4);
      expect(body['claimId'], 'claim-1');
      expect(body['fence'], 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a cashier never sees the manager flow in the panel', (
    tester,
  ) async {
    final identity = MainIdentityRepository(
      MainBackendClient(
        baseUrl: Uri.parse('https://test.invalid'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            return authResponse(role: 'Cashier');
          }
          if (request.url.path.endsWith('/staff/display-names')) {
            return http.Response(
              jsonEncode([
                {'id': 'staff-1', 'fullName': 'Thùy Linh'},
              ]),
              200,
            );
          }
          return http.Response(
            jsonEncode(snapshotJson(leaseEnds: '2026-11-07T11:59:00Z')),
            200,
          );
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
    expect(find.byKey(const ValueKey('cup-manage')), findsNothing);
    expect(find.textContaining('liên hệ quản lý'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
