import 'dart:async';
import 'dart:convert';

import 'package:aicos_mobile/models/order_cancellation.dart';
import 'package:aicos_mobile/models/order_line_cancellation.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_order_line_cancellation_repository.dart';
import 'package:aicos_mobile/screens/main_order_cancellation_screen.dart';
import 'package:aicos_mobile/screens/main_order_line_cancellation_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'table_transfer_split_test.dart' show identity, reply;

Map<String, dynamic> lineItem(
  String id,
  String name,
  int quantity, {
  int? original,
  int price = 50000,
}) => {
  'itemId': id,
  'productName': name,
  'optionsText': null,
  'note': null,
  'quantity': quantity,
  'originalQuantity': original,
  'unitPrice': price,
};

/// Backend double for line cancellation: one order with 3 coffees and 1 tea.
class LineApi {
  String? state;
  bool loseAck = false, offline = false, scopeOrder = false;
  int writeStatus = 200;
  List<Map<String, dynamic>> items = [
    lineItem('item-coffee', 'Cà phê', 3),
    lineItem('item-tea', 'Trà', 1, price: 30000),
  ];
  final writes = <http.Request>[];

  Map<String, dynamic> operation() => {
    'id': 'operation-id',
    'orderId': 'order-id',
    'sessionId': 'session-1',
    'branchId': 'branch-id',
    'state': state,
    'reason': 'Khách đổi ý',
    'reasonCode': null,
    'version': 1,
    'completedAtUtc': {'COMPLETED', 'REJECTED', 'ABORTED'}.contains(state)
        ? '2026-11-24T01:00:00Z'
        : null,
    'active': state == 'QUEUED' || state == 'APPLIED',
    'scope': scopeOrder ? 'ORDER' : 'LINES',
  };

  Map<String, dynamic> view() => {
    'orderId': 'order-id',
    'sessionId': 'session-1',
    'branchId': 'branch-id',
    'orderCode': 'OD01',
    'orderStatus': 'Pending',
    'amount': 180000,
    'fingerprint': 'a' * 64,
    'canRequest': state == null || state == 'COMPLETED',
    'reasonCode': state == null || state == 'COMPLETED'
        ? null
        : 'order.cancel_pending',
    'items': items,
    'operation': state == null ? null : operation(),
  };

  Future<http.Response> handle(http.Request r) async {
    if (offline) throw TimeoutException('Network unavailable');
    if (r.method == 'GET') return reply(view());
    writes.add(r);
    if (writeStatus != 200) return reply({'errorCode': 'x'}, writeStatus);
    state ??= 'QUEUED';
    if (loseAck) {
      loseAck = false;
      throw TimeoutException('Lost ACK after commit');
    }
    if (r.url.path.endsWith('/retry')) {
      state = 'COMPLETED';
      items = [
        lineItem('item-coffee', 'Cà phê', 1, original: 3),
        lineItem('item-tea', 'Trà', 1, price: 30000),
      ];
    }
    return reply(operation(), state == 'COMPLETED' ? 200 : 202);
  }

  Future<MainOrderLineCancellationRepository> repository() async =>
      MainOrderLineCancellationRepository(
        MainOperationsRepository(await identity(handle)),
        'order-id',
        'session-1',
        'branch-id',
      );
}

Future<void> openScreen(WidgetTester tester, LineApi api) async {
  final repo = await api.repository();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MainOrderLineCancellationScreen(repository: repo),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('models', () {
    test('a reduced line keeps its original quantity for display', () {
      final item = LineCancellationItem.fromJson(
        lineItem('i', 'Cà phê', 1, original: 3),
      );
      expect(item.reduced, isTrue);
      expect(item.originalQuantity, 3);
    });

    test('an original quantity that is not larger is rejected', () {
      expect(
        () => LineCancellationItem.fromJson(
          lineItem('i', 'Cà phê', 3, original: 3),
        ),
        throwsFormatException,
      );
      expect(
        () => LineCancellationItem.fromJson(lineItem('i', 'Cà phê', 0)),
        throwsFormatException,
      );
    });

    test('a request needs at least two units and no pending operation', () {
      final api = LineApi()..items = [lineItem('i', 'Trà', 1)];
      expect(
        () => LineCancellationView.fromJson(api.view()),
        throwsFormatException,
      );
    });

    test('operation scope defaults to ORDER and must be known', () {
      final json = LineApi().operation()..['state'] = 'COMPLETED';
      json['completedAtUtc'] = '2026-11-24T01:00:00Z';
      json['active'] = false;
      json.remove('scope');
      expect(OrderCancellationOperation.fromJson(json).scope, 'ORDER');
      json['scope'] = 'PARTIAL';
      expect(
        () => OrderCancellationOperation.fromJson(json),
        throwsFormatException,
      );
    });

    test('a finished line reduction does not block the whole-order view', () {
      final api = LineApi()..state = 'COMPLETED';
      final json = api.view()..remove('items');
      expect(OrderCancellationView.fromJson(json).canRequest, isTrue);
      // A finished whole-order cancellation still must not offer another request.
      api.scopeOrder = true;
      expect(
        () => OrderCancellationView.fromJson(api.view()..remove('items')),
        throwsFormatException,
      );
    });
  });

  group('repository', () {
    test(
      'sends the chosen lines once with one key and the fingerprint',
      () async {
        final api = LineApi();
        final repo = await api.repository();
        await repo.refresh();
        await repo.cancel({'item-coffee': 2, 'item-tea': 0}, 'Khách đổi ý');
        final request = api.writes.single;
        expect(request.url.path, '/api/v1/orders/order-id/line-cancellation');
        expect(request.headers['Idempotency-Key'], isNotEmpty);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['expectedSessionId'], 'session-1');
        expect(body['expectedFingerprint'], 'a' * 64);
        expect(body['lines'], [
          {'itemId': 'item-coffee', 'quantity': 2},
        ]);
        expect(repo.view!.operation!.state, 'QUEUED');
        expect(repo.view!.operation!.reducesLines, isTrue);
      },
    );

    test(
      'a lost answer is checked again with the same key, never as a new request',
      () async {
        final api = LineApi()..loseAck = true;
        final repo = await api.repository();
        await repo.refresh();
        await expectLater(
          repo.cancel({'item-coffee': 2}, 'Khách đổi ý'),
          throwsA(isA<MainBackendException>()),
        );
        expect(repo.uncertain, isTrue);
        final firstKey = api.writes.single.headers['Idempotency-Key'];
        await repo.retry();
        expect(api.writes, hasLength(2));
        expect(api.writes.last.headers['Idempotency-Key'], firstKey);
        expect(repo.uncertain, isFalse);
      },
    );

    test(
      'the retry of a known operation uses the cancellation retry route',
      () async {
        final api = LineApi();
        final repo = await api.repository();
        await repo.refresh();
        await repo.cancel({'item-coffee': 2}, 'Khách đổi ý');
        await repo.retry();
        expect(
          api.writes.last.url.path,
          '/api/v1/orders/order-id/cancellation/operation-id/retry',
        );
        expect(repo.view!.operation!.state, 'COMPLETED');
        expect(repo.view!.items.first.quantity, 1);
        expect(repo.view!.items.first.originalQuantity, 3);
      },
    );

    test(
      'local checks refuse empty, over-large, whole-order and short-reason requests',
      () async {
        final api = LineApi();
        final repo = await api.repository();
        await repo.refresh();
        expect(() => repo.cancel({}, 'Khách đổi ý'), throwsA(anything));
        expect(
          () => repo.cancel({'item-coffee': 4}, 'Khách đổi ý'),
          throwsA(anything),
        );
        expect(
          () => repo.cancel({'item-coffee': 3, 'item-tea': 1}, 'Khách đổi ý'),
          throwsA(anything),
        );
        expect(() => repo.cancel({'item-coffee': 1}, 'abc'), throwsA(anything));
        expect(
          () => repo.cancel({'unknown': 1}, 'Khách đổi ý'),
          throwsA(anything),
        );
        expect(api.writes, isEmpty);
      },
    );

    test('an answer for the wrong scope is not trusted', () async {
      final api = LineApi()..scopeOrder = true;
      final repo = await api.repository();
      await repo.refresh();
      await expectLater(
        repo.cancel({'item-coffee': 2}, 'Khách đổi ý'),
        throwsA(isA<FormatException>()),
      );
    });

    test('a refused request is dropped, not kept as uncertain', () async {
      final api = LineApi()..writeStatus = 409;
      final repo = await api.repository();
      await repo.refresh();
      await expectLater(
        repo.cancel({'item-coffee': 2}, 'Khách đổi ý'),
        throwsA(isA<MainBackendException>()),
      );
      expect(repo.uncertain, isFalse);
    });
  });

  group('screen', () {
    testWidgets(
      'steppers choose units, the button names the total, confirmation sends one command',
      (tester) async {
        final api = LineApi();
        await openScreen(tester, api);
        expect(find.text('Cà phê'), findsOneWidget);
        expect(find.text('Chọn món cần hủy'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('line-plus-item-coffee')));
        await tester.tap(find.byKey(const ValueKey('line-plus-item-coffee')));
        await tester.pump();
        expect(find.text('Hủy bớt 2 món'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('line-reason')),
          'Khách đổi ý',
        );
        await tester.ensureVisible(find.byKey(const ValueKey('line-submit')));
        await tester.tap(find.byKey(const ValueKey('line-submit')));
        await tester.pumpAndSettle();
        expect(find.textContaining('2 × Cà phê'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('line-confirm')));
        await tester.pumpAndSettle();
        expect(api.writes, hasLength(1));
        expect(find.byKey(const ValueKey('line-op-label')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('stepper stops at the line quantity and cannot go below zero', (
      tester,
    ) async {
      await openScreen(tester, LineApi());
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(const ValueKey('line-plus-item-tea')));
        await tester.pump();
      }
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('line-count-item-tea')))
            .data,
        '1',
      );
      await tester.tap(find.byKey(const ValueKey('line-minus-item-tea')));
      await tester.tap(find.byKey(const ValueKey('line-minus-item-tea')));
      await tester.pump();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('line-count-item-tea')))
            .data,
        '0',
      );
    });

    testWidgets(
      'choosing every unit is refused with a pointer to whole-order cancellation',
      (tester) async {
        final api = LineApi();
        await openScreen(tester, api);
        for (final id in [
          'item-coffee',
          'item-coffee',
          'item-coffee',
          'item-tea',
        ]) {
          await tester.tap(find.byKey(ValueKey('line-plus-$id')));
          await tester.pump();
        }
        await tester.enterText(
          find.byKey(const ValueKey('line-reason')),
          'Khách đổi ý',
        );
        await tester.ensureVisible(find.byKey(const ValueKey('line-submit')));
        await tester.tap(find.byKey(const ValueKey('line-submit')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Hủy cả đơn'), findsWidgets);
        expect(find.byKey(const ValueKey('line-confirm')), findsNothing);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('a short reason is refused before anything is sent', (
      tester,
    ) async {
      final api = LineApi();
      await openScreen(tester, api);
      await tester.tap(find.byKey(const ValueKey('line-plus-item-tea')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('line-submit')));
      await tester.tap(find.byKey(const ValueKey('line-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('line-error')), findsOneWidget);
      expect(api.writes, isEmpty);
    });

    testWidgets('a reduced line shows how many were cancelled', (tester) async {
      final api = LineApi()
        ..items = [
          lineItem('item-coffee', 'Cà phê', 1, original: 3),
          lineItem('item-tea', 'Trà', 1),
        ];
      await openScreen(tester, api);
      expect(find.textContaining('đã hủy bớt từ 3'), findsOneWidget);
    });

    testWidgets('a disabled backend is reported without changing anything', (
      tester,
    ) async {
      final api = LineApi()..offline = false;
      final repo =
          await MainOperationsRepository(
                await identity((r) async {
                  if (r.method == 'GET' &&
                      r.url.path.endsWith('/line-cancellation')) {
                    return reply({}, 503);
                  }
                  return api.handle(r);
                }),
              )
              .orderLineCancellation('order-id', 'session-1', 'branch-id')
              .let((r) async => r);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainOrderLineCancellationScreen(repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Hệ thống chưa bật hủy bớt món'),
        findsOneWidget,
      );
      expect(api.writes, isEmpty);
    });

    testWidgets(
      'the whole-order screen offers the line screen without changing its own state',
      (tester) async {
        final api = LineApi();
        final operations = MainOperationsRepository(
          await identity((r) async {
            if (r.url.path.endsWith('/line-cancellation')) return api.handle(r);
            // Whole-order view: still cancellable, no operation.
            return reply({
              'orderId': 'order-id',
              'sessionId': 'session-1',
              'branchId': 'branch-id',
              'orderCode': 'OD01',
              'fingerprint': 'a' * 64,
              'canRequest': true,
              'reasonCode': null,
              'operation': null,
            });
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MainOrderCancellationScreen(
              repository: operations.orderCancellation(
                'order-id',
                'session-1',
                'branch-id',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('open-line-cancellation')),
        );
        await tester.tap(find.byKey(const ValueKey('open-line-cancellation')));
        await tester.pumpAndSettle();
        expect(find.byType(MainOrderLineCancellationScreen), findsOneWidget);
        expect(find.text('Cà phê'), findsOneWidget);
        expect(api.writes, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
