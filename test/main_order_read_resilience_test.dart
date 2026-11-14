import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_order_detail_screen.dart';
import 'package:aicos_mobile/widgets/serving/main_order_detail_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show repository, authResponse;

void main() {
  test(
    'order adapter rejects mismatched response ID before reading metadata',
    () async {
      var metadataReads = 0;
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          if (request.url.path.contains('display-names')) metadataReads++;
          return jsonResponse(mainOrder(id: 'wrong-order'));
        }),
      );
      await identity.login('cashier', 'secret');
      await expectLater(
        MainOperationsRepository(identity).order('order-1'),
        throwsFormatException,
      );
      expect(metadataReads, 0);
    },
  );

  testWidgets(
    'order items remain visible when payment history unavailable; retry recovers',
    (tester) async {
      var offline = true;
      var writes = 0;
      final identity = repository(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/login')) return authResponse();
          if (request.method != 'GET') writes++;
          if (path.contains('display-names')) return jsonResponse([]);
          if (path == '/api/v1/orders/order-1') {
            return jsonResponse({
              ...mainOrder(),
              'type': 'Takeaway',
              'tableId': null,
              'tableNumber': null,
            });
          }
          if (path.contains('/transactions/')) {
            return offline ? http.Response('', 503) : jsonResponse([]);
          }
          if (path.endsWith('/settlement')) return http.Response('', 404);
          throw StateError('Unexpected endpoint $path');
        }),
      );
      await identity.login('cashier', 'secret');
      await tester.pumpWidget(
        MaterialApp(
          home: MainOrderDetailScreen(
            orderId: 'order-1',
            branchId: 'branch-id',
            repository: MainOperationsRepository(identity),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('BK-001'), findsOneWidget);
      expect(find.textContaining('Cà phê thử nghiệm'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Chưa tải được lịch sử thanh toán'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining('Chưa tải được lịch sử thanh toán'),
        findsOneWidget,
      );
      expect(find.text('Chưa có giao dịch được ghi nhận.'), findsNothing);
      var detail = tester.widget<MainOrderDetailView>(
        find.byType(MainOrderDetailView),
      );
      expect(detail.onCash, isNull);
      expect(detail.onDeliver, isNotNull);
      offline = false;
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      detail = tester.widget<MainOrderDetailView>(
        find.byType(MainOrderDetailView),
      );
      expect(detail.paymentHistoryError, isNull);
      expect(writes, 0);
    },
  );

  testWidgets(
    'wrong branch order is not rendered or followed with finance requests',
    (tester) async {
      var financeReads = 0;
      final identity = repository(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/login')) return authResponse();
          if (path.contains('/payments/')) financeReads++;
          if (path.contains('display-names')) return jsonResponse([]);
          return jsonResponse({...mainOrder(), 'branchId': 'wrong-branch'});
        }),
      );
      await identity.login('cashier', 'secret');
      await tester.pumpWidget(
        MaterialApp(
          home: MainOrderDetailScreen(
            orderId: 'order-1',
            branchId: 'branch-id',
            repository: MainOperationsRepository(identity),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('BK-001'), findsNothing);
      expect(find.text('Đơn không thuộc chi nhánh đang xem.'), findsOneWidget);
      expect(financeReads, 0);
    },
  );
}
