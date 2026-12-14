import 'dart:convert';

import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/desktop/main_kds_source.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../fixtures/main_operations_fixtures.dart';
import 'desktop_test_helpers.dart' show setWindow;
import '../main_identity_repository_test.dart'
    show authResponse, repository, userJson;

/// A fake Backend for the Barista workspace: the same routes, bodies and status codes the phone app talks to. It records every write with
/// its Idempotency-Key, so the tests can prove what was (and was not) sent.
class KitchenApi {
  final writes = <({String method, String path, String? key, String body})>[];
  final reads = <String>[];

  String t1Status = 'Pending';
  bool t1Accepted = false;
  bool t1Cancelling = false;
  bool cupStarted = false;

  /// The print jobs the fake Backend reports for ticket 1 (the app never invents or changes them).
  List<Map<String, dynamic>> jobs = [];

  /// The next write is lost: it reaches the Backend (state changes) but the answer never comes back.
  bool loseNextWrite = false;

  /// The next write is refused with this status.
  int? refuseNextWriteWith;
  bool listUnauthorized = false;

  /// The queue comes back one ticket per page (the first page says there are more), as a long queue does.
  bool onePerPage = false;

  Map<String, dynamic> ticket1({bool detail = false}) => {
    'ticket': {
      'id': 'ticket-1',
      'orderId': 'order-1',
      'orderCode': 'BAR-001',
      'tableNumber': 'S01',
      'status': t1Status,
      'remakeCount': 0,
      'totalCups': 2,
      'createdAtUtc': DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 4))
          .toIso8601String(),
    },
    'fulfillmentMode': 'WholeOrder',
    'recoveryHoldReason': null,
    'cancellationPending': t1Cancelling,
    'acceptance': t1Accepted
        ? {
            'acceptedBy': 'user-id',
            'acceptedName': 'Phúc',
            'acceptedAtUtc': '2026-12-01T02:01:00Z',
            'completedAtUtc': null,
          }
        : null,
    if (detail) ...{
      'areaName': 'Tầng trệt',
      'items': [
        {
          'id': 'item-1',
          'productName': 'Latte',
          'quantity': 2,
          'note': 'Ít đá',
        },
      ],
      'cups': <Object>[],
      'printJobs': jobs,
    },
  };

  Map<String, dynamic> ticket2({bool detail = false}) => {
    'ticket': {
      'id': 'ticket-2',
      'orderId': 'order-2',
      'orderCode': 'BAR-002',
      'tableNumber': 'L02',
      'status': 'Brewing',
      'remakeCount': 0,
      'totalCups': 1,
      'createdAtUtc': DateTime.now()
          .toUtc()
          .subtract(const Duration(minutes: 8))
          .toIso8601String(),
    },
    'fulfillmentMode': 'CupV1',
    'recoveryHoldReason': null,
    'cancellationPending': false,
    'acceptance': {
      'acceptedBy': 'user-id',
      'acceptedName': 'Phúc',
      'acceptedAtUtc': '2026-12-01T02:01:00Z',
      'completedAtUtc': null,
    },
    if (detail) ...{
      'areaName': 'Lầu 1',
      'items': [
        {'id': 'item-2', 'productName': 'Trà đào', 'quantity': 1, 'note': null},
      ],
      'cups': <Object>[],
      'printJobs': <Object>[],
    },
  };

  Map<String, dynamic> get cupSnapshot => {
    'serverTimeUtc': DateTime.now().toUtc().toIso8601String(),
    'recoveryHoldReason': null,
    'leasePolicyApproved': true,
    'eligibleForBar': true,
    'cups': [
      {
        'productName': 'Trà đào',
        'cup': {
          'id': 'cup-1',
          'orderCupIndex': 1,
          'version': 3,
          'preparationCycle': 0,
          'preparation': cupStarted ? 'Brewing' : 'Pending',
          'service': 'Waiting',
        },
        'claim': null,
        'route': null,
      },
    ],
  };

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/login') || path.endsWith('/active-branch'))
      return authResponse(role: 'Barista');
    if (path.endsWith('/me')) return jsonResponse(userJson(role: 'Barista'));
    if (request.method == 'POST' || request.method == 'PUT') {
      writes.add((
        method: request.method,
        path: path,
        key: request.headers['Idempotency-Key'],
        body: request.body,
      ));
      if (refuseNextWriteWith case final code?) {
        refuseNextWriteWith = null;
        return http.Response(
          jsonEncode({'errorCode': 'conflict'}),
          code,
          headers: {'content-type': 'application/json'},
        );
      }
      if (path.endsWith('/ticket-1/accept')) {
        t1Accepted = true;
        t1Status = 'Brewing';
      }
      if (path.endsWith('/ticket-1/status')) t1Status = 'ReadyForPickup';
      if (path.endsWith('/cups/cup-1/start')) cupStarted = true;
      if (loseNextWrite) {
        loseNextWrite = false;
        throw http.ClientException('answer lost');
      }
      return jsonResponse({'id': 'x', 'status': 'ok'});
    }
    reads.add(request.url.toString());
    if (path.endsWith('/branches/active')) {
      return jsonResponse([
        {'id': 'branch-id', 'name': 'Chi nhánh thử', 'status': 'Active'},
      ]);
    }
    if (path.contains('/identity/branches/')) {
      return jsonResponse({
        'id': 'branch-id',
        'name': 'Chi nhánh thử',
        'status': 'Active',
      });
    }
    if (path.endsWith('/staff/capabilities')) {
      return jsonResponse({'conditionalTicketUpdatesVersion': 1});
    }
    if (path.endsWith('/barista/tickets')) {
      if (listUnauthorized) return http.Response('{}', 401);
      if (onePerPage) {
        final offset = int.parse(request.url.queryParameters['offset']!);
        return jsonResponse({
          'items': [offset == 0 ? ticket1() : ticket2()],
          'offset': offset,
          'hasMore': offset == 0,
        });
      }
      return jsonResponse({
        'items': [ticket1(), ticket2()],
        'offset': 0,
        'hasMore': false,
      });
    }
    if (path.endsWith('/tickets/ticket-1')) {
      return jsonResponse(ticket1(detail: true));
    }
    if (path.endsWith('/tickets/ticket-2')) {
      return jsonResponse(ticket2(detail: true));
    }
    if (path.contains('/print-jobs/') && path.endsWith('/preview')) {
      final id = path.split('/').reversed.elementAt(1);
      final job = jobs.firstWhere((j) => j['id'] == id);
      return jsonResponse({
        'status': job['status'],
        'html': '<html><body>preview</body></html>',
        'document': {
          'kind': job['kind'] == 'SLIP' ? 'SLIP' : 'LABELS',
          'brand': 'AICOS',
          'orderCode': 'BAR-001',
          'location': 'Bàn S01',
          'orderedAtUtc': '2026-12-01T02:00:00Z',
          'acceptedAtUtc': '2026-12-01T02:01:00Z',
          'acceptedName': 'Phúc',
          'lines': [
            {'name': 'Latte', 'options': 'Ít đá', 'copies': 2},
          ],
        },
      });
    }
    if (path.endsWith('/summary')) return jsonResponse({'waiting': 1});
    if (path.endsWith('/table-summary')) return jsonResponse(<Object>[]);
    if (path.endsWith('/kitchen/cups')) return jsonResponse(cupSnapshot);
    throw StateError('Unexpected GET $path');
  }

  Future<DesktopKdsController> controller({VoidCallback? onExpired}) async {
    final identity = repository(MockClient(handle));
    await identity.login('barista', 'test');
    return DesktopKdsController(
      source: MainKdsSource(MainOperationsRepository(identity), 'branch-id'),
      actorName: 'Phúc',
      onExpired: onExpired,
    )..load();
  }

  Iterable<({String method, String path, String? key, String body})> posts(
    String suffix,
  ) => writes.where((w) => w.path.endsWith(suffix));
}

/// Lets the controller's chained futures finish.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('reading the queue and a ticket sends no write', () async {
    final api = KitchenApi();
    final kds = await api.controller();
    await settle();
    expect(kds.tickets.map((t) => t.ticket.code), ['BAR-001', 'BAR-002']);
    // A list row has no lines yet; selecting reads them.
    expect(kds.tickets.first.hasDetail, isFalse);
    kds.select('ticket-1');
    await settle();
    expect(kds.selected!.items.single['productName'], 'Latte');
    expect(kds.selected!.area, 'Tầng trệt');
    expect(api.writes, isEmpty);
    kds.dispose();
  });

  test(
    'a queue longer than one page is read through, so the "more tickets" warning does not show',
    () async {
      final api = KitchenApi()..onePerPage = true;
      final kds = await api.controller();
      await settle();
      expect(kds.tickets.map((t) => t.ticket.code), ['BAR-001', 'BAR-002']);
      expect(kds.hasMore, isFalse);
      final lists = api.reads.where((u) => u.contains('/barista/tickets?'));
      expect(lists, hasLength(2));
      expect(lists.every((u) => u.contains('limit=100')), isTrue);
      expect(api.writes, isEmpty);
      kds.dispose();
    },
  );

  test(
    'accepting sends the status and cycle it was read with, with an Idempotency-Key',
    () async {
      final api = KitchenApi();
      final kds = await api.controller();
      await settle();
      kds.select('ticket-1');
      await settle();
      await kds.accept();
      await settle();
      final accept = api.posts('/ticket-1/accept').single;
      expect(accept.key, isNotEmpty);
      expect(jsonDecode(accept.body), {
        'expectedStatus': 'Pending',
        'expectedRemakeCount': 0,
      });
      expect(kds.notice, contains('Đã tiếp nhận BAR-001'));
      expect(kds.columnOf(kds.selected!), KdsColumn.brewing);
      kds.dispose();
    },
  );

  test(
    'a lost answer blocks everything and the retry repeats the same key and body',
    () async {
      final api = KitchenApi()..loseNextWrite = true;
      final kds = await api.controller();
      await settle();
      kds.select('ticket-1');
      await settle();
      await kds.accept();
      await settle();
      expect(kds.uncertain, isNotNull);
      expect(kds.canAccept, isFalse);
      expect(kds.canFinish, isFalse);
      // The screen was re-read (the ticket really changed) but no second accept went out.
      expect(api.posts('/ticket-1/accept'), hasLength(1));

      await kds.retryUncertain();
      await settle();
      final sent = api.posts('/ticket-1/accept').toList();
      expect(sent, hasLength(2));
      expect(sent[1].key, sent[0].key);
      expect(sent[1].body, sent[0].body);
      expect(kds.uncertain, isNull);
      kds.dispose();
    },
  );

  test(
    'a stale accept (409) is explained, the list re-read, and nothing is left pending',
    () async {
      final api = KitchenApi()..refuseNextWriteWith = 409;
      final kds = await api.controller();
      await settle();
      kds.select('ticket-1');
      await settle();
      await kds.accept();
      await settle();
      expect(kds.problem, isNotNull);
      expect(kds.uncertain, isNull);
      expect(api.posts('/ticket-1/accept'), hasLength(1));
      // The next attempt is allowed and goes out as a fresh request.
      await kds.accept();
      await settle();
      expect(api.posts('/ticket-1/accept'), hasLength(2));
      expect(kds.problem, isNull);
      kds.dispose();
    },
  );

  test(
    'finishing a whole-order ticket checks capability and sends the conditional update',
    () async {
      final api = KitchenApi()
        ..t1Status = 'Brewing'
        ..t1Accepted = true;
      final kds = await api.controller();
      await settle();
      kds.select('ticket-1');
      await settle();
      expect(kds.canFinish, isTrue);
      await kds.markReady();
      await settle();
      final put = api.writes.singleWhere((w) => w.method == 'PUT');
      expect(put.path, endsWith('/tickets/ticket-1/status'));
      expect(jsonDecode(put.body), {
        'status': 'ReadyForPickup',
        'expectedStatus': 'Brewing',
        'expectedRemakeCount': 0,
      });
      expect(api.reads.any((r) => r.contains('/staff/capabilities')), isTrue);
      expect(kds.columnOf(kds.selected!), KdsColumn.ready);
      kds.dispose();
    },
  );

  test(
    'finishing a ticket someone else already finished is a refusal, not an overwrite',
    () async {
      final api = KitchenApi()
        ..t1Status = 'Brewing'
        ..t1Accepted = true
        ..refuseNextWriteWith = 409;
      final kds = await api.controller();
      await settle();
      kds.select('ticket-1');
      await settle();
      await kds.markReady();
      await settle();
      expect(kds.problem, isNotNull);
      expect(kds.columnOf(kds.selected!), KdsColumn.brewing);
      kds.dispose();
    },
  );

  test(
    'a cup-by-cup ticket loads its cups and a cup command carries the version it saw',
    () async {
      final api = KitchenApi();
      final kds = await api.controller();
      await settle();
      kds.select('ticket-2');
      await settle();
      expect(kds.cups!.cups.single.index, 1);
      // A cup-by-cup ticket is never finished as a whole.
      expect(kds.canFinish, isFalse);
      expect(kds.canCup, isTrue);
      await kds.cupAction(kds.cups!.cups.single);
      await settle();
      final start = api.posts('/cups/cup-1/start').single;
      expect(start.key, isNotEmpty);
      expect(jsonDecode(start.body)['expectedVersion'], 3);
      expect(kds.cups!.cups.single.preparation, 'Brewing');
      kds.dispose();
    },
  );

  test('a lost answer on a cup command is retried with the same key', () async {
    final api = KitchenApi()..loseNextWrite = true;
    final kds = await api.controller();
    await settle();
    kds.select('ticket-2');
    await settle();
    await kds.cupAction(kds.cups!.cups.single);
    await settle();
    expect(kds.uncertain, isNotNull);
    expect(kds.canCup, isFalse);
    await kds.retryUncertain();
    await settle();
    final sent = api.posts('/cups/cup-1/start').toList();
    expect(sent, hasLength(2));
    expect(sent[1].key, sent[0].key);
    expect(sent[1].body, sent[0].body);
    expect(kds.uncertain, isNull);
    kds.dispose();
  });

  test(
    'a ticket whose cancellation is being verified cannot be accepted',
    () async {
      final api = KitchenApi()..t1Cancelling = true;
      final kds = await api.controller();
      await settle();
      kds.select('ticket-1');
      await settle();
      expect(kds.canAccept, isFalse);
      await kds.accept();
      expect(api.writes, isEmpty);
      kds.dispose();
    },
  );

  test(
    'when the hệ thống ends the sign-in the app is told, and nothing is shown as loaded',
    () async {
      final api = KitchenApi()..listUnauthorized = true;
      var expired = 0;
      final kds = await api.controller(onExpired: () => expired++);
      await settle();
      expect(expired, 1);
      expect(kds.tickets, isEmpty);
      kds.dispose();
    },
  );

  Future<(KitchenApi, DesktopSession)> pumpMain(WidgetTester tester) async {
    setWindow(tester, const Size(1366, 768));
    final api = KitchenApi();
    final session = DesktopSession(
      MainDesktopAuth(repository(MockClient(api.handle)), tenantCode: 't'),
    );
    addTearDown(session.dispose);
    await session.loadBranches();
    expect(
      await session.signIn(account: 'a', password: 'b', branchId: 'branch-id'),
      isTrue,
    );
    await tester.pumpWidget(DesktopApp(session: session));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    return (api, session);
  }

  testWidgets(
    'a server session shows the server queue, never the Demo tickets',
    (tester) async {
      await pumpMain(tester);
      expect(find.byKey(const Key('kds-ticket-BAR-001')), findsOneWidget);
      expect(find.byKey(const Key('kds-ticket-BAR-002')), findsOneWidget);
      expect(find.byKey(const Key('kds-ticket-BK-2041')), findsNothing);
      expect(find.text('MÁY CHỦ'), findsOneWidget);
    },
  );

  testWidgets(
    'accepting through the screen sends one request and shows the result',
    (tester) async {
      final (api, _) = await pumpMain(tester);
      await tester.tap(find.byKey(const Key('kds-ticket-BAR-001')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      // The lines were read when the ticket was selected.
      expect(find.text('Latte'), findsOneWidget);
      await tester.tap(find.byKey(const Key('kds-accept')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(api.posts('/ticket-1/accept'), hasLength(1));
      expect(find.textContaining('Đã tiếp nhận BAR-001'), findsOneWidget);
    },
  );

  testWidgets(
    'a lost answer shows the retry button; it resends the same request',
    (tester) async {
      final (api, _) = await pumpMain(tester);
      api.loseNextWrite = true;
      await tester.tap(find.byKey(const Key('kds-ticket-BAR-001')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const Key('kds-accept')));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(find.text('Gửi lại đúng yêu cầu cũ'), findsOneWidget);
      // The Backend did apply it (the list shows the ticket as taken); every command is still off while the answer is unknown.
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('kds-ready')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Gửi lại đúng yêu cầu cũ'));
      await tester.pump();
      await tester.pump();
      await tester.pump();
      final sent = api.posts('/ticket-1/accept').toList();
      expect(sent, hasLength(2));
      expect(sent[1].key, sent[0].key);
      expect(find.text('Gửi lại đúng yêu cầu cũ'), findsNothing);
    },
  );

  testWidgets('a sign-in ended by the hệ thống returns to the sign-in screen', (
    tester,
  ) async {
    final (api, session) = await pumpMain(tester);
    api.listUnauthorized = true;
    await tester.tap(find.byKey(const Key('kds-refresh')));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(session.signedIn, isFalse);
    expect(find.byKey(const Key('login-submit')), findsOneWidget);
    expect(find.textContaining('hết hạn'), findsOneWidget);
  });

  group('printing goes through the hệ thống', () {
    Map<String, dynamic> job(String id, String kind, String status) => {
      'id': id,
      'kind': kind,
      'status': status,
      'createdAtUtc': '2026-12-01T02:01:00Z',
      'printedAtUtc': status == 'PRINTED' ? '2026-12-01T02:02:00Z' : null,
      'testOutput': false,
    };

    Future<(KitchenApi, DesktopSession)> pumpAccepted(
      WidgetTester tester,
      List<Map<String, dynamic>> jobs,
    ) async {
      setWindow(tester, const Size(1366, 768));
      final api = KitchenApi()
        ..t1Status = 'Brewing'
        ..t1Accepted = true
        ..jobs = jobs;
      final session = DesktopSession(
        MainDesktopAuth(repository(MockClient(api.handle)), tenantCode: 't'),
      );
      addTearDown(session.dispose);
      await session.loadBranches();
      await session.signIn(account: 'a', password: 'b', branchId: 'branch-id');
      await tester.pumpWidget(DesktopApp(session: session));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      await tester.tap(find.byKey(const Key('kds-ticket-BAR-001')));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      return (api, session);
    }

    testWidgets(
      'the jobs show the status the hệ thống reported, and nothing marks them printed',
      (tester) async {
        final (api, _) = await pumpAccepted(tester, [
          job('j1', 'SLIP', 'PRINTED'),
          job('j2', 'LABELS', 'UNKNOWN'),
          job('j3', 'SLIP', 'QUEUED'),
        ]);
        expect(find.text('Đã xác minh in thành công'), findsOneWidget);
        expect(find.textContaining('Chưa xác minh kết quả in'), findsOneWidget);
        expect(find.text('Đang chờ in'), findsOneWidget);
        expect(api.posts('/labels'), isEmpty);
        expect(api.writes.where((w) => w.method == 'PUT'), isEmpty);
      },
    );

    testWidgets(
      'a preview is a read: it shows the hệ thống document and says it proves nothing',
      (tester) async {
        final (api, _) = await pumpAccepted(tester, [
          job('j1', 'SLIP', 'PRINTED'),
        ]);
        await tester.ensureVisible(find.byKey(const Key('kds-job-preview-0')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('kds-job-preview-0')));
        await tester.pumpAndSettle();
        expect(find.text('Phiếu pha chế'), findsWidgets);
        expect(
          find.textContaining('không xác nhận máy in đã in'),
          findsOneWidget,
        );
        expect(api.writes, isEmpty);
      },
    );

    testWidgets(
      'labels: the cashier picks lines, one command with a key is sent, and the notice says paper is unconfirmed',
      (tester) async {
        final (api, _) = await pumpAccepted(tester, []);
        await tester.ensureVisible(find.byKey(const Key('kds-labels')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('kds-labels')));
        await tester.pumpAndSettle();
        expect(find.text('In tem dán ly'), findsWidgets);
        await tester.tap(find.textContaining('In tem ('));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        final sent = api.posts('/ticket-1/labels').toList();
        expect(sent, hasLength(1));
        expect(sent.single.key, isNotEmpty);
        final body = jsonDecode(sent.single.body) as Map<String, dynamic>;
        expect((body['items'] as List).single['itemId'], 'item-1');
        expect((body['items'] as List).single['copies'], 2);
        expect(find.textContaining('chưa xác nhận giấy đã in'), findsOneWidget);
      },
    );

    testWidgets('labels are off for a ticket nobody accepted yet', (
      tester,
    ) async {
      setWindow(tester, const Size(1366, 768));
      final api = KitchenApi();
      final session = DesktopSession(
        MainDesktopAuth(repository(MockClient(api.handle)), tenantCode: 't'),
      );
      addTearDown(session.dispose);
      await session.loadBranches();
      await session.signIn(account: 'a', password: 'b', branchId: 'branch-id');
      await tester.pumpWidget(DesktopApp(session: session));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      await tester.tap(find.byKey(const Key('kds-ticket-BAR-001')));
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      await tester.ensureVisible(find.byKey(const Key('kds-labels')));
      await tester.pump();
      expect(
        tester
            .widget<OutlinedButton>(find.byKey(const Key('kds-labels')))
            .onPressed,
        isNull,
      );
    });

    testWidgets(
      'reprint asks first; an unverified job carries the risk acknowledgement; a queued one cannot be reprinted',
      (tester) async {
        final (api, _) = await pumpAccepted(tester, [
          job('j1', 'SLIP', 'UNKNOWN'),
          job('j2', 'SLIP', 'QUEUED'),
        ]);
        await tester.ensureVisible(find.byKey(const Key('kds-job-reprint-0')));
        await tester.pump();
        expect(
          tester
              .widget<TextButton>(find.byKey(const Key('kds-job-reprint-1')))
              .onPressed,
          isNull,
          reason: 'a job that is queued or printing is not reprinted',
        );
        await tester.tap(find.byKey(const Key('kds-job-reprint-0')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('có thể tạo thêm một bản đã in'),
          findsOneWidget,
        );
        expect(api.posts('/reprint-slip'), isEmpty);
        await tester.tap(find.text('Quay lại'));
        await tester.pumpAndSettle();
        expect(api.posts('/reprint-slip'), isEmpty);

        await tester.tap(find.byKey(const Key('kds-job-reprint-0')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('kds-reprint-confirm')));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        final sent = api.posts('/ticket-1/reprint-slip').toList();
        expect(sent, hasLength(1));
        final body = jsonDecode(sent.single.body) as Map<String, dynamic>;
        expect(body['reprintOf'], 'j1');
        expect(body['confirmUnknownRisk'], true);
      },
    );

    testWidgets(
      'a lost answer on a print request blocks everything and the retry repeats the same request',
      (tester) async {
        final api = KitchenApi()
          ..t1Status = 'Brewing'
          ..t1Accepted = true
          ..loseNextWrite = true;
        setWindow(tester, const Size(1366, 768));
        final session = DesktopSession(
          MainDesktopAuth(repository(MockClient(api.handle)), tenantCode: 't'),
        );
        addTearDown(session.dispose);
        await session.loadBranches();
        await session.signIn(
          account: 'a',
          password: 'b',
          branchId: 'branch-id',
        );
        await tester.pumpWidget(DesktopApp(session: session));
        for (var i = 0; i < 4; i++) {
          await tester.pump();
        }
        await tester.tap(find.byKey(const Key('kds-ticket-BAR-001')));
        for (var i = 0; i < 4; i++) {
          await tester.pump();
        }
        await tester.ensureVisible(find.byKey(const Key('kds-labels')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('kds-labels')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('In tem ('));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        expect(find.text('Gửi lại đúng yêu cầu cũ'), findsOneWidget);
        expect(
          tester
              .widget<OutlinedButton>(find.byKey(const Key('kds-labels')))
              .onPressed,
          isNull,
        );
        await tester.tap(find.text('Gửi lại đúng yêu cầu cũ'));
        for (var i = 0; i < 6; i++) {
          await tester.pump();
        }
        final sent = api.posts('/ticket-1/labels').toList();
        expect(sent, hasLength(2));
        expect(sent[1].key, sent[0].key);
        expect(sent[1].body, sent[0].body);
      },
    );
  });
}
