import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_table_detail_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/screens/main_order_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/main_payment_history.dart';
import 'package:aicos_mobile/widgets/serving/main_kitchen_ticket_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show authResponse;

void main() {
  test(
    'settlement adapter uses read-only API, supports old runtime and rejects wrong scope',
    () async {
      var mode = 'old';
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) return authResponse();
            expect(request.method, 'GET');
            expect(
              request.url.path,
              '/api/v1/payments/orders/order-1/settlement',
            );
            if (mode == 'old') return jsonResponse({}, 404);
            return jsonResponse({
              'orderId': 'order-1',
              'branchId': mode == 'wrong' ? 'other' : 'branch-id',
              'state': 'AwaitingOrderSync',
              'netReceived': 20000,
            });
          }),
        ),
      );
      await identity.login('cashier', 'test-only');
      final repository = MainOperationsRepository(identity);
      expect(await repository.settlement('order-1', 'branch-id'), isNull);
      mode = 'current';
      final snapshot = await repository.settlement('order-1', 'branch-id');
      expect(snapshot!.label, contains('Chờ đồng bộ đơn'));
      expect(snapshot.netReceived, 20000);
      mode = 'wrong';
      await expectLater(
        repository.settlement('order-1', 'branch-id'),
        throwsA(isA<FormatException>()),
      );
    },
  );

  testWidgets(
    'settlement failure keeps order details visible and session valid',
    (tester) async {
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) return authResponse();
            expect(request.method, 'GET');
            if (request.url.path.endsWith('/settlement')) {
              return jsonResponse({}, 403);
            }
            if (request.url.path.contains('/transactions/')) {
              return jsonResponse([]);
            }
            return jsonResponse({...mainOrder(), 'type': 'Takeaway'});
          }),
        ),
      );
      await identity.login('cashier', 'test-only');
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainOrderDetailScreen(
            orderId: 'order-1',
            branchId: 'branch-id',
            repository: MainOperationsRepository(identity),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('BK-001'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Chưa tải được kết quả đối soát'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Chưa tải được kết quả đối soát'),
        findsOneWidget,
      );
      expect(identity.user, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Barista sees preparation options and notes; Cashier cannot start brewing',
    (tester) async {
      final ticket = MainKitchenTicket.fromJson({
        'id': 'ticket-1',
        'orderId': 'order-1',
        'orderCode': 'BK-001',
        'orderType': 'DineIn',
        'tableNumber': 'S01',
        'status': 'Pending',
        'totalCups': 1,
        'createdAtUtc': '2026-11-03T03:00:00Z',
        'items': [
          {
            'productName': 'Cà phê',
            'quantity': 1,
            'note': 'Lớn · Ít đá | Không đường',
          },
        ],
      });
      final transitions = <String>[];
      for (final canPrepare in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: MainKitchenTicketCard(
                ticket: ticket,
                canPrepare: canPrepare,
                onStatus: transitions.add,
              ),
            ),
          ),
        );
        expect(
          find.textContaining('Lớn · Ít đá | Không đường'),
          findsOneWidget,
        );
        expect(find.textContaining('Nhận phiếu:'), findsOneWidget);
        expect(
          find.text('Bắt đầu pha chế'),
          canPrepare ? findsOneWidget : findsNothing,
        );
        if (canPrepare) await tester.tap(find.text('Bắt đầu pha chế'));
      }
      expect(transitions, ['Brewing']);
    },
  );

  test('delivered unpaid order stays unpaid and cannot be delivered again', () {
    final order = MainOrder.fromJson(
      mainOrder()..['deliveredAtUtc'] = '2026-11-03T03:20:00Z',
    );
    expect(order.statusLabel, 'Đã giao món');
    expect(order.paymentLabel, 'Chưa thanh toán');
    expect(order.canDeliver, isFalse);
    expect(MainOrder.fromJson(mainOrder()).canDeliver, isTrue);
  });

  test(
    'table detail refreshes real table and keeps delivered and voided rounds separate',
    () async {
      var status = 'Available';
      final calls = <String>[];
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) return authResponse();
            expect(request.method, 'GET');
            calls.add(request.url.path);
            if (request.url.path.contains('/dining-tables/')) {
              return jsonResponse(diningTable(status: status));
            }
            if (request.url.path.endsWith('/sessions')) {
              return jsonResponse([
                {
                  'id': 'session-1',
                  'tableId': 'table-1',
                  'tableCode': 'S01',
                  'openedAtUtc': '2026-11-03T03:00:00Z',
                  'due': 20000,
                },
              ]);
            }
            return jsonResponse({
              'total': 20000,
              'due': 20000,
              'orders': [
                {
                  ...mainOrder(),
                  'orderId': 'order-1',
                  'readyAtUtc': '2026-11-03T03:15:00Z',
                  'deliveredAtUtc': '2026-11-03T03:20:00Z',
                },
                {
                  ...mainOrder(id: 'void-1'),
                  'orderId': 'void-1',
                  'orderCode': 'VOID-001',
                  'status': 'Unfulfillable',
                },
              ],
            });
          }),
        ),
      );
      await identity.login('cashier', 'test-only');
      final repository = MainTableDetailRepository(
        MainOperationsRepository(identity),
        MainDiningTable.fromJson(diningTable()),
      );
      addTearDown(repository.dispose);
      await repository.refresh();
      expect(repository.loadError, isNull);
      expect(
        repository.table.orders.first.items.single.status,
        OrderItemStatus.served,
      );
      expect(repository.table.orders.first.orderedBy, 'Thu ngân thử nghiệm');
      expect(repository.table.orders.first.barCompletedAt, isNotNull);
      expect(repository.table.orders.last.isCancelled, isTrue);
      expect(
        repository.table.orders.last.items.single.status,
        OrderItemStatus.cancelled,
      );
      expect(repository.total, 20000);
      expect(repository.due, 20000);
      expect(
        repository.table.orders.first.bill,
        isNull,
      ); // No invented print/payment record.
      status = 'OutOfService';
      await repository.refresh();
      expect(repository.diningTable.canOrder, isFalse);
      expect(
        repository.table.status,
        TableStatus.cleaning,
      ); // Presentation only.
      expect(calls.where((p) => p.contains('/dining-tables/')), hasLength(2));
    },
  );

  test('table response from a different branch is rejected', () async {
    final identity = MainIdentityRepository(
      MainBackendClient(
        baseUrl: Uri.parse('https://gateway.example.test'),
        client: MockClient(
          (request) async => request.url.path.endsWith('/login')
              ? authResponse()
              : jsonResponse(diningTable()..['branchId'] = 'other-branch'),
        ),
      ),
    );
    await identity.login('cashier', 'test-only');
    await expectLater(
      MainOperationsRepository(identity).table('table-1', 'branch-id'),
      throwsA(isA<FormatException>()),
    );
  });

  testWidgets(
    'payment evidence metadata fits Android widths without enabling mutations',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [360.0, 393.0, 430.0]) {
        tester.view.physicalSize = Size(width, 1000);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: MainPaymentHistory(
                  payments: [
                    {
                      'status': 'Succeeded',
                      'method': 'Cash',
                      'amount': 12000000,
                      'transactionRef': 'AICOS0123456789012345',
                      'createdAtUtc': '2026-11-03T03:00:00Z',
                      'paidAtUtc': '2026-11-03T03:20:00Z',
                      'cashierUserId': '01234567-0123-4567-8901-234567890123',
                      'paidLate': true,
                      'refundedAmount': 5000,
                    },
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Thu ngân: Chưa xác minh tên'),
          findsOneWidget,
        );
        expect(find.textContaining('Nhận tiền lúc'), findsOneWidget);
        expect(find.textContaining('cần đối soát'), findsOneWidget);
        for (final button in tester.widgetList<OutlinedButton>(
          find.byType(OutlinedButton),
        )) {
          expect(button.onPressed, isNull);
        }
        expect(tester.takeException(), isNull, reason: '$width');
      }
    },
  );
}
