import 'dart:convert';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_order_actor_repository.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/create_order/customization_option_header.dart';
import 'package:aicos_mobile/widgets/serving/main_kitchen_ticket_card.dart';
import 'package:aicos_mobile/widgets/table_detail/order_round_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show repository, authResponse;

void main() {
  test(
    'own creator name uses authenticated identity without directory API',
    () async {
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          throw StateError(
            'No directory request is needed for the signed-in user',
          );
        }),
      );
      await identity.login('cashier', 'test-only');
      expect(await MainOrderActorRepository(identity).names(['user-id']), {
        'user-id': 'Thu ngân thử nghiệm',
      });
    },
  );

  test(
    'missing directory preserves own name without attributing other staff',
    () async {
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          expect(request.url.queryParameters['ids'], 'other-staff');
          return jsonResponse({}, 404);
        }),
      );
      await identity.login('cashier', 'test-only');
      expect(
        await MainOrderActorRepository(
          identity,
        ).names(['user-id', 'other-staff']),
        {'user-id': 'Thu ngân thử nghiệm'},
      );
    },
  );

  test('Kitchen ticket reads remake cycle, legacy response starts at zero', () {
    final json = <String, dynamic>{
      'id': 'ticket-1',
      'orderId': 'order-1',
      'orderCode': 'BK-1',
      'status': 'Pending',
      'totalCups': 1,
      'items': <Object>[],
    };
    expect(MainKitchenTicket.fromJson(json).remakeCount, 0);
    expect(
      MainKitchenTicket.fromJson({...json, 'remakeCount': 3}).remakeCount,
      3,
    );
  });
  test(
    'add round fails closed on an old server and sends expected session',
    () async {
      var supported = false;
      var writes = 0;
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.endsWith('/capabilities')) {
            return jsonResponse({
              ...counterCapabilities,
              'expectedTableSession': supported,
            });
          }
          expect(request.method, 'POST');
          expect(jsonDecode(request.body)['expectedSessionId'], 'session-1');
          expect(request.headers['Idempotency-Key'], 'same-attempt');
          writes++;
          return jsonResponse(mainOrder());
        }),
      );
      await identity.login('cashier', 'test-only');
      final operations = MainOperationsRepository(identity);
      Future<MainOrder> submit() => operations.createOrder(
        branchId: 'branch-id',
        requestId: 'same-attempt',
        table: MainDiningTable.fromJson(diningTable()),
        expectedSessionId: 'session-1',
        items: [
          {'productId': 'product-1', 'quantity': 1},
        ],
      );
      await expectLater(submit(), throwsA(isA<AuthenticationException>()));
      expect(writes, 0);
      supported = true;
      await submit();
      expect(writes, 1);
    },
  );

  test(
    'actor names are bounded, deduplicated and never invented on a missing API',
    () async {
      var reads = 0;
      var oldServer = false;
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          expect(request.method, 'GET');
          expect(request.url.path, '/api/v1/identity/staff/display-names');
          reads++;
          final ids = request.url.queryParameters['ids']!.split(',');
          expect(ids.length, lessThanOrEqualTo(50));
          if (oldServer) return jsonResponse({}, 404);
          return jsonResponse([
            for (final id in ids) {'id': id, 'fullName': 'Người tạo $id'},
            {'id': 'unrequested', 'fullName': 'Không được nhận'},
          ]);
        }),
      );
      await identity.login('cashier', 'test-only');
      final actors = MainOrderActorRepository(identity);
      final names = await actors.names([
        ...List.generate(53, (i) => 'staff-$i'),
        'staff-0',
      ]);
      expect(names.length, 53);
      expect(reads, 2);
      expect(names.containsKey('unrequested'), isFalse);
      oldServer = true;
      expect(await actors.names(['staff-0']), isEmpty);
      expect(identity.user, isNotNull);
    },
  );

  test(
    'transfer uses the session API and validates the server result',
    () async {
      var supported = false;
      var writes = 0;
      var wrongResult = false;
      final source = MainDiningTable.fromJson(diningTable());
      final target = MainDiningTable.fromJson(diningTable(id: 'table-2'));
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.endsWith('/capabilities')) {
            return jsonResponse({
              'counterTableTransfer': supported,
              'durableTableTransfer': supported,
            });
          }
          expect(request.method, 'POST');
          expect(
            request.url.path,
            '/api/v1/orders/qr/sessions/session-1/transfer',
          );
          expect(jsonDecode(request.body), {
            'expectedTableId': source.id,
            'targetQrToken': target.qrToken,
          });
          writes++;
          return jsonResponse({
            'sessionId': 'session-1',
            'tableId': wrongResult ? 'wrong-table' : target.id,
            'tableCode': target.code,
            'operationId': 'transfer-operation',
            'syncStatus': 'COMPLETED',
          });
        }),
      );
      await identity.login('cashier', 'test-only');
      final operations = MainOperationsRepository(identity);
      Future<void> transfer() =>
          operations.transferTableSession('session-1', source, target);
      await expectLater(transfer(), throwsA(isA<AuthenticationException>()));
      expect(writes, 0);
      supported = true;
      await transfer();
      expect(writes, 1);
      wrongResult = true;
      await expectLater(transfer(), throwsFormatException);
      expect(
        writes,
        2,
      ); // Explicit calls only; no automatic retry/fake local transfer.
    },
  );

  testWidgets('real actor metadata and long option labels fit Android widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final ticket = MainKitchenTicket.fromJson({
      'id': 'ticket-1',
      'orderId': 'order-1',
      'orderCode': 'BK-001',
      'orderType': 'DineIn',
      'status': 'ReadyForPickup',
      'tableNumber': 'S01',
      'totalCups': 1,
      'items': [],
      'cashierName': 'Nguyễn Thùy Linh',
      'orderedAtUtc': '2026-11-05T03:15:00Z',
      'createdAtUtc': '2026-11-05T03:16:00Z',
    });
    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ListView(
              children: [
                MainKitchenTicketCard(
                  ticket: ticket,
                  canPrepare: false,
                  onStatus: (_) {},
                ),
                CustomizationOptionHeader(
                  icon: Icons.icecream_outlined,
                  title: 'Topping',
                  description: 'Chọn nhiều loại theo sở thích',
                  value: 'Trân châu trắng · Thạch cà phê · Kem sữa · Hạt sen',
                  active: true,
                  expanded: true,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Người gọi món: Nguyễn Thùy Linh'), findsOneWidget);
      expect(find.textContaining('Gọi lúc:'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '$width');
    }
  });

  testWidgets(
    'main order menu exposes unsupported actions disabled without Demo mutation',
    (tester) async {
      final order = TableOrderRound(
        code: 'BK-001',
        itemCount: 1,
        barStatus: BarOrderStatus.waiting,
        amount: 20000,
        orderedAt: '14:15',
      );
      OrderRoundAction? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: OrderRoundCard(
              index: 0,
              order: order,
              readOnly: true,
              onAction: (action) => selected = action,
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      final entries = tester
          .widgetList<PopupMenuItem<OrderRoundAction>>(
            find.byType(PopupMenuItem<OrderRoundAction>),
          )
          .toList();
      expect(
        entries.where((entry) => entry.enabled).map((entry) => entry.value),
        [OrderRoundAction.viewDetails],
      );
      await tester.tap(find.text('Xem chi tiết'));
      await tester.pumpAndSettle();
      expect(selected, OrderRoundAction.viewDetails);
    },
  );
}
