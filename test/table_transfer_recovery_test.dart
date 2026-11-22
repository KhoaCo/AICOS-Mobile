import 'dart:async';
import 'dart:convert';

import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_table_transfer_repository.dart';
import 'package:aicos_mobile/screens/main_table_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/table_detail/table_transfer_pending_dialog.dart';
import 'package:aicos_mobile/widgets/table_detail/table_transfer_recovery_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show repository, authResponse;
import 'session_bill_backend_integration_test.dart' show SessionBillApi;
import 'table_transfer_split_test.dart' show identity, reply;

final _source = MainDiningTable.fromJson(diningTable());
final _target = MainDiningTable.fromJson(diningTable(id: 'table-2'));

JsonObject _receipt({String state = 'PENDING_SYNC'}) => {
  'id': 'op-1',
  'sessionId': 'session-1',
  'sourceTableId': 'table-1',
  'sourceCode': 'S01',
  'tableId': 'table-2',
  'tableCode': 'S02',
  'branchId': 'branch-id',
  'actorId': 'user-id',
  'createdAtUtc': '2026-11-22T03:00:00Z',
  'syncStatus': state,
};

JsonObject _ack({String state = 'PENDING_SYNC'}) => {
  'operationId': 'op-1',
  'sessionId': 'session-1',
  'tableId': 'table-2',
  'tableCode': 'S02',
  'syncStatus': state,
};

void main() {
  test(
    'lost ACK resumes the same target/key/body without selecting an empty table',
    () async {
      final writes = <http.Request>[];
      final auth = await identity((r) async {
        if (r.method == 'GET') return reply({'durableTableTransfer': true});
        writes.add(r);
        if (writes.length == 1) throw TimeoutException('Lost ACK after commit');
        return reply(_ack(state: 'COMPLETED'));
      });
      final repo = MainTableTransferRepository(auth);
      await expectLater(
        repo.move('session-1', _source, _target),
        throwsException,
      );
      final pending = repo.pendingForTable(_source.id)!;
      expect(pending.operationId, isNull);
      expect(repo.pendingForTable(_target.id)?.sessionId, 'session-1');
      expect((await repo.resume(pending))['syncStatus'], 'COMPLETED');
      expect(writes, hasLength(2));
      expect(writes.first.body, writes.last.body);
      expect(
        writes.first.headers['Idempotency-Key'],
        writes.last.headers['Idempotency-Key'],
      );
      expect(repo.pendingForTable(_source.id), isNull);
    },
  );

  test(
    'known operation recovers using GET only and is single flight',
    () async {
      final read = Completer<http.Response>();
      var writes = 0, reads = 0;
      final auth = await identity((r) async {
        if (r.url.path.endsWith('/capabilities')) {
          return reply({'durableTableTransfer': true});
        }
        if (r.method == 'POST') {
          writes++;
          return reply(_ack());
        }
        reads++;
        return read.future;
      });
      final repo = MainTableTransferRepository(auth);
      await repo.move('session-1', _source, _target);
      final pending = repo.pendingForTable(_source.id)!;
      final first = repo.resume(pending);
      await expectLater(repo.resume(pending), throwsException);
      read.complete(reply(_receipt(state: 'COMPLETED')));
      expect((await first)['syncStatus'], 'COMPLETED');
      expect(writes, 1);
      expect(reads, 1);
      expect(repo.pendingForTable(_source.id), isNull);
    },
  );

  for (final field in [
    'id',
    'sessionId',
    'branchId',
    'sourceTableId',
    'tableId',
    'tableCode',
    'syncStatus',
  ]) {
    test(
      'a mismatched $field cannot clear pending custody or report completion',
      () async {
        final auth = await identity((r) async {
          if (r.url.path.endsWith('/capabilities')) {
            return reply({'durableTableTransfer': true});
          }
          return reply(
            r.method == 'POST'
                ? _ack()
                : (_receipt(state: 'COMPLETED')..[field] = 'wrong'),
          );
        });
        final repo = MainTableTransferRepository(auth);
        await repo.move('session-1', _source, _target);
        final pending = repo.pendingForTable(_source.id)!;
        await expectLater(repo.resume(pending), throwsException);
        expect(repo.pendingForTable(_source.id)?.operationId, 'op-1');
      },
    );
  }

  test(
    'a conflict during uncertain replay does not discard the original request',
    () async {
      var writes = 0;
      final auth = await identity((r) async {
        if (r.method == 'GET') return reply({'durableTableTransfer': true});
        if (++writes == 1) throw TimeoutException('No ACK');
        return reply({}, 409);
      });
      final repo = MainTableTransferRepository(auth);
      await expectLater(
        repo.move('session-1', _source, _target),
        throwsException,
      );
      await expectLater(
        repo.resume(repo.pendingForTable(_source.id)!),
        throwsException,
      );
      expect(repo.pendingForTable(_source.id), isNotNull);
      final other = MainDiningTable.fromJson(diningTable(id: 'table-3'));
      await expectLater(
        repo.move('session-1', _source, other),
        throwsException,
      );
      expect(writes, 2);
    },
  );

  test(
    'relogin as another actor cannot inspect or replay the old request',
    () async {
      var actor = 'user-id', writes = 0;
      final auth = repository(
        MockClient((r) async {
          if (r.url.path.endsWith('/login')) {
            final data = jsonDecode(authResponse().body) as JsonObject;
            (data['user'] as JsonObject)['id'] = actor;
            return reply(data);
          }
          if (r.method == 'GET') return reply({'durableTableTransfer': true});
          writes++;
          throw TimeoutException('No ACK');
        }),
      );
      await auth.login('cashier', 'test-only');
      final repo = MainTableTransferRepository(auth);
      await expectLater(
        repo.move('session-1', _source, _target),
        throwsException,
      );
      final pending = repo.pendingForTable(_source.id)!;
      actor = 'another-user';
      await auth.login('other', 'test-only');
      expect(repo.pendingForTable(_source.id), isNull);
      await expectLater(repo.resume(pending), throwsException);
      expect(writes, 1);
    },
  );

  test('cold-start history is branch/table scoped and read-only', () async {
    var foreign = false;
    final auth = await identity((r) async {
      expect(r.method, 'GET');
      expect(r.url.path, '/api/v1/orders/qr/transfers');
      expect(r.url.queryParameters, {
        'branchId': 'branch-id',
        'tableId': 'table-1',
      });
      return reply([
        _receipt()..['branchId'] = foreign ? 'other' : 'branch-id',
      ]);
    });
    final repo = MainTableTransferRepository(auth);
    expect(await repo.historyForTable(_source), hasLength(1));
    foreign = true;
    await expectLater(repo.historyForTable(_source), throwsFormatException);
  });

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'source table without an active session can verify the old move at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final api = _RecoveryApi();
        final seed = await api.details();
        addTearDown(seed.dispose);
        await expectLater(
          seed.source.tableTransfers.move('session-1', _source, _target),
          throwsException,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MainTableDetailScreen(
              table: seed.diningTable,
              repository: seed.source,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TableTransferRecoveryCard), findsOneWidget);
        expect(find.text('Xác minh chuyển bàn'), findsOneWidget);
        await tester.ensureVisible(find.text('Xác minh chuyển bàn'));
        await tester.tap(find.text('Xác minh chuyển bàn'));
        await tester.pumpAndSettle();
        expect(find.byType(TableTransferPendingDialog), findsOneWidget);
        expect(find.text('Chưa xác minh chuyển bàn'), findsOneWidget);
        await tester.tap(find.text('Xác minh yêu cầu cũ'));
        await tester.pumpAndSettle();
        expect(find.text('Đang đồng bộ chuyển bàn'), findsOneWidget);
        expect(api.transfers, hasLength(2));
        expect(api.transfers.first.body, api.transfers.last.body);
        expect(
          api.transfers.first.headers['Idempotency-Key'],
          api.transfers.last.headers['Idempotency-Key'],
        );
        await tester.tap(find.text('Đóng thông báo'));
        await tester.pumpAndSettle();
        expect(find.byType(TableTransferRecoveryCard), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets(
    'after reopening, table history verifies durable sync using GET only',
    (tester) async {
      final api = _RecoveryApi();
      final seed = await api.details();
      addTearDown(seed.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainTableDetailScreen(
            table: seed.diningTable,
            repository: seed.source,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TableTransferRecoveryCard), findsNothing);
      await tester.ensureVisible(find.text('Lịch sử chuyển'));
      await tester.tap(find.text('Lịch sử chuyển'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('S01 → S02'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kiểm tra đồng bộ'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kitchen chưa xác nhận'), findsOneWidget);
      api.synced = true;
      await tester.tap(find.text('Kiểm tra đồng bộ'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<MainTableDetailScreen>(find.byType(MainTableDetailScreen))
            .table
            .id,
        'table-2',
      );
      expect(api.transfers, isEmpty);
      expect(api.historyReads, greaterThanOrEqualTo(3));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _RecoveryApi extends SessionBillApi {
  final transfers = <http.Request>[];
  bool synced = false;
  int historyReads = 0;
  @override
  Future<http.Response> handle(http.Request r) async {
    if (r.url.path == '/api/v1/orders/qr/transfers') {
      expect(r.method, 'GET');
      historyReads++;
      return reply([_receipt()]);
    }
    if (r.url.path == '/api/v1/orders/qr/transfers/op-1') {
      expect(r.method, 'GET');
      historyReads++;
      return reply(_receipt(state: synced ? 'COMPLETED' : 'PENDING_SYNC'));
    }
    if (r.url.path.endsWith('/capabilities')) {
      return reply({'durableTableTransfer': true});
    }
    if (r.method == 'POST' && r.url.path.endsWith('/transfer')) {
      transfers.add(r);
      if (transfers.length == 1) throw TimeoutException('Lost ACK');
      return reply(_ack());
    }
    if (r.url.path.endsWith('/sessions')) {
      return reply([
        {
          'id': 'session-1',
          'tableId': 'table-2',
          'tableCode': 'S02',
          'openedAtUtc': '2026-11-22T02:00:00Z',
          'due': 20000,
        },
      ]);
    }
    if (r.url.path.contains('/dining-tables/')) {
      return reply(
        r.url.path.endsWith('/table-2')
            ? diningTable(id: 'table-2', status: 'Occupied')
            : diningTable(),
      );
    }
    return super.handle(r);
  }
}
