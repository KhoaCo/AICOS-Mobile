import 'dart:async';
import 'dart:convert';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_split_bill_repository.dart';
import 'package:aicos_mobile/repositories/main_table_transfer_repository.dart';
import 'package:aicos_mobile/screens/main_split_bill_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show authResponse;

http.Response reply(Object value, [int code = 200]) => http.Response(
  jsonEncode(value),
  code,
  headers: {'content-type': 'application/json'},
);
Future<MainIdentityRepository> identity(
  Future<http.Response> Function(http.Request) handle,
) async {
  final repo = MainIdentityRepository(
    MainBackendClient(
      baseUrl: Uri.parse('https://gateway.example.test'),
      client: MockClient(
        (r) async => r.url.path.endsWith('/login') ? authResponse() : handle(r),
      ),
    ),
  );
  await repo.login('cashier', 'test-only');
  return repo;
}

JsonObject splitPlan({int version = 0, List<JsonObject> groups = const []}) {
  final allocated = groups
      .expand((g) => jsonObjects(g['items']))
      .fold<int>(0, (v, i) => v + (i['quantity'] as int) * 50000);
  return {
    'billId': 'bill-id',
    'sessionId': 'session-1',
    'branchId': 'branch-id',
    'version': version,
    'fingerprint': 'f' * 64,
    'rootStatus': 'DRAFT',
    'rootTotal': 150000,
    'stale': false,
    'editable': true,
    'paymentAvailable': false,
    'allocatedSubtotal': allocated,
    'unallocatedSubtotal': 150000 - allocated,
    'lines': [
      {
        'orderItemId': 'item-1',
        'orderId': 'order-1',
        'orderCode': 'OD01',
        'name': 'Cà phê',
        'quantity': 3,
        'unitPrice': 50000,
        'total': 150000,
        'options': 'Ít đá',
      },
    ],
    'groups': groups,
  };
}

void main() {
  test(
    'transfer is single flight before capability and pending sync retains same key',
    () async {
      final cap = Completer<http.Response>();
      final writes = <http.Request>[];
      var gets = 0;
      final auth = await identity((r) async {
        if (r.url.path.endsWith('/capabilities')) {
          return ++gets == 1
              ? await cap.future
              : reply({'durableTableTransfer': true});
        }
        writes.add(r);
        return reply({
          'sessionId': 'session-1',
          'tableId': 'target',
          'tableCode': 'S02',
          'operationId': 'op-1',
          'syncStatus': writes.length == 1 ? 'PENDING_SYNC' : 'COMPLETED',
        });
      });
      final repo = MainTableTransferRepository(auth);
      final source = MainDiningTable.fromJson(diningTable()),
          target = MainDiningTable.fromJson({
            ...diningTable(id: 'target'),
            'tableCode': 'S02',
          });
      final first = repo.move('session-1', source, target);
      await expectLater(
        repo.move('session-1', source, target),
        throwsException,
      );
      cap.complete(reply({'durableTableTransfer': true}));
      expect((await first)['syncStatus'], 'PENDING_SYNC');
      expect(
        (await repo.move('session-1', source, target))['syncStatus'],
        'COMPLETED',
      );
      expect(writes, hasLength(2));
      expect(writes[0].body, writes[1].body);
      expect(
        writes[0].headers['Idempotency-Key'],
        writes[1].headers['Idempotency-Key'],
      );
    },
  );
  test(
    'split timeout reuses exact request and rejects a foreign bill scope',
    () async {
      final writes = <http.Request>[];
      var foreign = false;
      final auth = await identity((r) async {
        if (r.method == 'GET') {
          return reply({
            ...splitPlan(),
            'branchId': foreign ? 'other' : 'branch-id',
          });
        }
        writes.add(r);
        return writes.length == 1
            ? reply({}, 500)
            : reply(splitPlan(version: 1));
      });
      final repo = MainSplitBillRepository(
        auth,
        'bill-id',
        'session-1',
        'branch-id',
      );
      await repo.refresh();
      await expectLater(repo.save([]), throwsException);
      expect(repo.uncertain, isTrue);
      expect(() => repo.save([]), throwsException);
      await repo.retry();
      expect(
        writes[0].headers['Idempotency-Key'],
        writes[1].headers['Idempotency-Key'],
      );
      expect(writes[0].body, writes[1].body);
      foreign = true;
      await expectLater(repo.refresh(), throwsFormatException);
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'split group allocation saves via API and never collects money at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final writes = <http.Request>[];
        var stored = splitPlan();
        final auth = await identity((r) async {
          if (r.method == 'GET') return reply(stored);
          expect(r.method, 'PUT');
          writes.add(r);
          final body = jsonDecode(r.body) as JsonObject;
          stored = splitPlan(version: 1, groups: jsonObjects(body['groups']));
          return reply(stored);
        });
        final repo = MainSplitBillRepository(
          auth,
          'bill-id',
          'session-1',
          'branch-id',
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MainSplitBillScreen(repository: repo),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Thêm nhóm'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), 'Nhóm A');
        await tester.tap(find.text('Xác nhận'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Chọn món'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButton<int>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Áp dụng vào bản nháp'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lưu phân bổ'));
        await tester.pumpAndSettle();
        expect(writes, hasLength(1));
        expect(find.textContaining('100.000'), findsWidgets);
        expect(
          tester
              .widget<OutlinedButton>(
                find.widgetWithText(
                  OutlinedButton,
                  'Thanh toán nhóm · Chờ duyệt',
                ),
              )
              .onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  testWidgets(
    'disabled split feature shows error without a fabricated bill or writes',
    (tester) async {
      final auth = await identity((r) async {
        expect(r.method, 'GET');
        return reply({}, 503);
      });
      await tester.pumpWidget(
        MaterialApp(
          home: MainSplitBillScreen(
            repository: MainSplitBillRepository(
              auth,
              'bill-id',
              'session-1',
              'branch-id',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Hệ thống chưa bật quản lý nhóm thanh toán.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Lưu phân bổ'),
            )
            .onPressed,
        isNull,
      );
    },
  );
}
