import 'dart:convert';

import 'package:aicos_mobile/repositories/main_barista_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/barista_ticket_screen.dart';
import 'package:aicos_mobile/screens/main_barista_screen.dart';
import 'package:aicos_mobile/widgets/barista/barista_labels_sheet.dart';
import 'package:aicos_mobile/widgets/barista/barista_print_preview.dart';
import 'package:aicos_mobile/widgets/barista/barista_summary_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart'
    show authResponse, repository, userJson;

class BaristaApi {
  final posts = <({String path, String? key, String body})>[];
  final gets = <Uri>[];
  bool accepted = false, loseFirst = false, failMetrics = false;
  Map<String, dynamic> get row => {
    'ticket': {
      'id': 'ticket-1',
      'orderId': 'order-1',
      'orderCode': 'BAR-001',
      'tableNumber': 'S01',
      'orderType': 'DineIn',
      'status': accepted ? 'Brewing' : 'Pending',
      'remakeCount': 0,
      'totalCups': 2,
      'createdAtUtc': '2026-11-14T02:00:00Z',
    },
    'fulfillmentMode': 'WholeOrder',
    'recoveryHoldReason': null,
    'acceptance': accepted
        ? {
            'acceptedBy': 'user-id',
            'acceptedName': 'Phúc',
            'acceptedAtUtc': '2026-11-14T02:01:00Z',
            'completedAtUtc': null,
          }
        : null,
    'items': [
      {
        'id': 'item-1',
        'productName': 'Latte',
        'quantity': 2,
        'note': 'Size L · Đường 50% · Ít đá · Trân châu',
      },
    ],
    'cups': <Object>[],
    'printJobs': accepted
        ? [
            {
              'id': 'job-1',
              'kind': 'SLIP',
              'status': 'QUEUED',
              'createdAtUtc': '2026-11-14T02:01:00Z',
              'testOutput': false,
            },
          ]
        : <Object>[],
  };
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/login')) return authResponse(role: 'Barista');
    if (path.endsWith('/me')) return jsonResponse(userJson(role: 'Barista'));
    if (request.method == 'POST') {
      posts.add((
        path: path,
        key: request.headers['Idempotency-Key'],
        body: request.body,
      ));
      if (path.endsWith('/accept')) accepted = true;
      if (loseFirst && posts.length == 1) {
        throw http.ClientException('test timeout');
      }
      return jsonResponse({'id': 'job-1', 'status': 'QUEUED'});
    }
    gets.add(request.url);
    if (path.endsWith('/branches/branch-id')) {
      return jsonResponse({
        'id': 'branch-id',
        'name': 'Chi nhánh thử nghiệm',
        'isActive': true,
      });
    }
    if (path.endsWith('/floor-plan')) return jsonResponse(floorPlan());
    if (path.endsWith('/summary')) {
      if (failMetrics) return http.Response('{}', 503);
      return jsonResponse({
        'waiting': 1,
        'brewing': 0,
        'completedCups': 2,
        'averageSeconds': 60,
      });
    }
    if (path.endsWith('/table-summary')) {
      return jsonResponse([
        {'tableNumber': 'S01', 'status': 'Pending', 'orders': 1, 'cups': 2},
      ]);
    }
    if (path.endsWith('/tickets')) {
      return jsonResponse({
        'items': [row],
        'offset': 0,
        'hasMore': false,
      });
    }
    if (path.endsWith('/tickets/ticket-1')) return jsonResponse(row);
    throw StateError('Unexpected GET $path');
  }

  Future<MainOperationsRepository> operations() async {
    final identity = repository(MockClient(handle));
    await identity.login('barista', 'test');
    return MainOperationsRepository(identity);
  }
}

void main() {
  test(
    'opening ticket only reads; lost response retry preserves key and payload',
    () async {
      final api = BaristaApi()..loseFirst = true;
      final repo = BaristaTicketRepository(await api.operations(), 'ticket-1');
      await repo.refresh();
      expect(api.posts, isEmpty);
      await repo.command('accept', {
        'expectedStatus': 'Pending',
        'expectedRemakeCount': 0,
      });
      expect(repo.uncertain, isTrue);
      await repo.refresh();
      expect(api.posts, hasLength(1));
      await repo.retry();
      expect(api.posts, hasLength(2));
      expect(api.posts[0].key, api.posts[1].key);
      expect(api.posts[0].body, api.posts[1].body);
      expect(repo.uncertain, isFalse);
      repo.dispose();
    },
  );
  test(
    'table and history filters reach hệ thống; list GET does not print',
    () async {
      final api = BaristaApi();
      final repo = MainBaristaRepository(await api.operations(), 'branch-id')
        ..table = 'S01'
        ..history = true;
      await repo.load();
      expect(
        api.gets
            .firstWhere((u) => u.path.endsWith('/tickets'))
            .queryParameters['tableNumber'],
        'S01',
      );
      expect(repo.error, isNull);
      expect(repo.tickets.single.label, 'Chờ tiếp nhận');
      expect(api.posts, isEmpty);
      repo.dispose();
    },
  );
  test(
    'metrics failure preserves real tickets without inventing table counts',
    () async {
      final api = BaristaApi()..failMetrics = true;
      final repo = MainBaristaRepository(await api.operations(), 'branch-id');
      await repo.load();
      expect(repo.tickets, hasLength(1));
      expect(repo.error, isNull);
      expect(repo.metricsError, isNotNull);
      expect(repo.summary, isEmpty);
      expect(api.posts, isEmpty);
      repo.dispose();
    },
  );
  test('pending command cannot be retried after sign out', () async {
    final api = BaristaApi()..loseFirst = true;
    final operations = await api.operations();
    final repo = BaristaTicketRepository(operations, 'ticket-1');
    await repo.refresh();
    await repo.command('accept', {
      'expectedStatus': 'Pending',
      'expectedRemakeCount': 0,
    });
    expect(repo.uncertain, isTrue);
    await operations.identity.logout();
    final sent = api.posts.length;
    await expectLater(repo.retry(), throwsException);
    expect(api.posts, hasLength(sent));
    repo.dispose();
  });
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('label selection and summary stay responsive at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 950);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      List<Map<String, dynamic>>? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  const BaristaSummaryPanel(
                    summary: {
                      'waiting': 24,
                      'brewing': 8,
                      'completedCups': 123,
                      'averageSeconds': 90,
                    },
                  ),
                  FilledButton(
                    onPressed: () async {
                      result =
                          await showModalBottomSheet<
                            List<Map<String, dynamic>>
                          >(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => SizedBox(
                              height: 650,
                              child: BaristaLabelsSheet(
                                items: [
                                  {
                                    'id': 'one',
                                    'productName': 'Latte trân châu đường đen',
                                    'quantity': 2,
                                    'note':
                                        'Size L · Đường 50% · Ít đá · Topping trân châu',
                                  },
                                ],
                              ),
                            ),
                          );
                    },
                    child: const Text('Mở'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tăng số tem'));
      await tester.pump();
      expect(find.text('In tem (3)'), findsOneWidget);
      await tester.tap(find.text('In tem (3)'));
      await tester.pumpAndSettle();
      expect(result, [
        {'itemId': 'one', 'copies': 3},
      ]);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'accept unlocks manual labels; opening and cancelling do not send print',
    (tester) async {
      final api = BaristaApi();
      final operations = await api.operations();
      await tester.pumpWidget(
        MaterialApp(
          home: BaristaTicketScreen(
            operations: operations,
            ticketId: 'ticket-1',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('IN TEM DÁN LY'), findsNothing);
      expect(api.posts, isEmpty);
      await tester.tap(find.text('TIẾP NHẬN ĐƠN'));
      await tester.pumpAndSettle();
      expect(api.posts, hasLength(1));
      expect(find.text('IN TEM DÁN LY'), findsOneWidget);
      await tester.tap(find.text('IN TEM DÁN LY'));
      await tester.pumpAndSettle();
      expect(api.posts, hasLength(1));
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(api.posts, hasLength(1));
      expect(jsonDecode(api.posts.single.body)['expectedStatus'], 'Pending');
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Barista home and table view contain no cashier or attendance actions',
    (tester) async {
      final api = BaristaApi();
      await tester.pumpWidget(
        MaterialApp(
          home: MainBaristaScreen(operations: await api.operations()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chi nhánh thử nghiệm'), findsOneWidget);
      expect(find.text('Chấm công'), findsNothing);
      expect(find.text('Thanh toán'), findsNothing);
      await tester.tap(find.text('Sơ đồ bàn'));
      await tester.pumpAndSettle();
      expect(find.text('Bàn S01'), findsOneWidget);
      expect(find.textContaining('Chờ: 1'), findsOneWidget);
      expect(find.text('Chuyển bàn'), findsNothing);
      expect(api.posts, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'label preview has no price or ordinal and never sends commands',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: BaristaPrintPreview(
            preview: {
              'status': 'UNKNOWN',
              'html': '<html></html>',
              'document': {
                'kind': 'LABELS',
                'brand': 'AICOS Coffee',
                'orderCode': 'BAR-001',
                'location': 'Bàn S01',
                'orderedAtUtc': '2026-11-14T02:00:00Z',
                'lines': [
                  {'name': 'Latte', 'options': 'Size L · Ít đá', 'copies': 2},
                ],
              },
            },
          ),
        ),
      );
      expect(find.text('Latte'), findsNWidgets(2));
      expect(find.textContaining(RegExp(r'Ly\s+\d+\s*/')), findsNothing);
      expect(find.textContaining('đ'), findsWidgets);
      expect(find.textContaining('55.000'), findsNothing);
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'Barista home and accepted detail fit $width without mutations',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = BaristaApi();
        final operations = await api.operations();
        await tester.pumpWidget(
          MaterialApp(home: MainBaristaScreen(operations: operations)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        api.accepted = true;
        await tester.pumpWidget(
          MaterialApp(
            home: BaristaTicketScreen(
              operations: operations,
              ticketId: 'ticket-1',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('IN TEM DÁN LY'), findsOneWidget);
        expect(api.posts, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
