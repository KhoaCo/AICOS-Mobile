import 'dart:async';
import 'dart:convert';
import 'package:aicos_mobile/models/order_cancellation.dart';
import 'package:aicos_mobile/models/barista_ticket.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_order_cancellation_repository.dart';
import 'package:aicos_mobile/screens/main_order_cancellation_screen.dart';
import 'package:aicos_mobile/widgets/table_detail/order_round_card.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'table_transfer_split_test.dart' show identity, reply;
import 'session_bill_backend_integration_test.dart' show backendBill;
import 'package:aicos_mobile/models/session_backend_bill.dart';

class CancelApi {
  String? state, key;
  String branch = 'branch-id';
  bool loseAck = false, offline = false;
  final writes = <http.Request>[];
  Map<String, dynamic> operation() => {
    'id': 'operation-id',
    'orderId': 'order-id',
    'sessionId': 'session-1',
    'branchId': branch,
    'state': state,
    'reason': 'Khách đổi ý',
    'reasonCode': null,
    'version': 1,
    'completedAtUtc': {'COMPLETED', 'REJECTED', 'ABORTED'}.contains(state)
        ? '2026-11-19T01:00:00Z'
        : null,
    'active': state == 'QUEUED' || state == 'APPLIED',
  };
  Map<String, dynamic> view() => {
    'orderId': 'order-id',
    'sessionId': 'session-1',
    'branchId': branch,
    'orderCode': 'OD01',
    'fingerprint': 'a' * 64,
    'canRequest': state == null,
    'reasonCode': state == null ? null : 'order.cancel_pending',
    'operation': state == null ? null : operation(),
  };
  Future<http.Response> handle(http.Request r) async {
    if (offline) throw TimeoutException('Network unavailable');
    if (r.method == 'GET') return reply(view());
    writes.add(r);
    key ??= r.headers['Idempotency-Key'];
    state ??= 'QUEUED';
    if (loseAck) {
      loseAck = false;
      throw TimeoutException('Lost ACK after commit');
    }
    if (r.url.path.endsWith('/retry')) state = 'COMPLETED';
    return reply(operation(), state == 'COMPLETED' ? 200 : 202);
  }

  Future<MainOrderCancellationRepository> repository() async =>
      MainOrderCancellationRepository(
        MainOperationsRepository(await identity(handle)),
        'order-id',
        'session-1',
        'branch-id',
      );
}

void main() {
  test(
    'pending cancellation blocks Cash before form; malformed flags fail closed',
    () {
      final json = backendBill();
      (json['quote'] as Map)['orderCancellationPending'] = true;
      expect(SessionBackendBill.fromJson(json).canCollect, isFalse);
      (json['quote'] as Map)['orderCancellationPending'] = 'false';
      expect(() => SessionBackendBill.fromJson(json), throwsFormatException);
    },
  );
  test(
    'pending never becomes completed locally; retry uses the same operation',
    () async {
      final api = CancelApi();
      final repo = await api.repository();
      await repo.refresh();
      await repo.cancel('Khách đổi ý');
      expect(repo.view!.operation!.state, 'QUEUED');
      expect(
        jsonDecode(api.writes.single.body)['expectedSessionId'],
        'session-1',
      );
      await repo.retry();
      expect(api.writes.last.url.path.endsWith('/operation-id/retry'), isTrue);
      expect(repo.view!.operation!.state, 'COMPLETED');
      expect(repo.view!.canRequest, isFalse);
    },
  );
  test(
    'lost ACK preserves key and body rather than creating a second cancellation',
    () async {
      final api = CancelApi()..loseAck = true;
      final repo = await api.repository();
      await repo.refresh();
      await expectLater(repo.cancel('Khách đổi ý'), throwsA(anything));
      expect(repo.uncertain, isTrue);
      await repo.retry();
      expect(api.writes[0].body, api.writes[1].body);
      expect(
        api.writes[0].headers['Idempotency-Key'],
        api.writes[1].headers['Idempotency-Key'],
      );
      expect(repo.view!.operation!.active, isTrue);
    },
  );
  test(
    'reopen loads pending server operation without creating another request',
    () async {
      final api = CancelApi()..state = 'APPLIED';
      final repo = await api.repository();
      await repo.refresh();
      expect(repo.view!.operation!.state, 'APPLIED');
      expect(api.writes, isEmpty);
      expect(() => repo.cancel('Khách đổi ý'), throwsA(anything));
    },
  );
  test('wrong branch and unknown result are rejected', () async {
    final api = CancelApi()..branch = 'other-branch';
    final repo = await api.repository();
    await expectLater(repo.refresh(), throwsFormatException);
    expect(repo.view, isNull);
    final malformed = api.operation()..['state'] = 'MAGIC';
    expect(
      () => OrderCancellationOperation.fromJson(malformed),
      throwsFormatException,
    );
  });
  test('network failure clears actionable view', () async {
    final api = CancelApi();
    final repo = await api.repository();
    await repo.refresh();
    api.offline = true;
    await expectLater(repo.refresh(), throwsA(anything));
    expect(repo.view, isNull);
  });
  test(
    'Barista displays cancellation hold instead of invitation to accept',
    () {
      final ticket = BaristaTicket.fromJson({
        'ticket': {'status': 'Pending'},
        'fulfillmentMode': 'WholeOrder',
        'cancellationPending': true,
      });
      expect(ticket.cancellationPending, isTrue);
      expect(ticket.label, contains('chưa được pha'));
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('cancellation confirmation and layout at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = CancelApi();
      final repo = await api.repository();
      await tester.pumpWidget(
        MaterialApp(home: MainOrderCancellationScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Khách đổi ý');
      await tester.tap(find.widgetWithText(FilledButton, 'Yêu cầu hủy đơn'));
      await tester.pumpAndSettle();
      expect(api.writes, isEmpty);
      expect(find.text('Yêu cầu hủy cả đơn?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Yêu cầu hủy'));
      await tester.pumpAndSettle();
      expect(repo.view!.operation!.active, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'real cancellation menu enables only cancellation review, leaving item edit disabled',
    (tester) async {
      OrderRoundAction? action;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderRoundCard(
              index: 0,
              order: const TableOrderRound(
                code: 'OD01',
                orderedAt: '10:00',
                itemCount: 1,
                barStatus: BarOrderStatus.waiting,
                amount: 50000,
              ),
              readOnly: true,
              allowCancellationReview: true,
              onAction: (value) => action = value,
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hủy / kiểm tra hủy đơn'));
      await tester.pumpAndSettle();
      expect(action, OrderRoundAction.cancelOrder);
    },
  );
}
