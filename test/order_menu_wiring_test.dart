import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/screens/create_order_screen.dart';
import 'package:aicos_mobile/screens/main_order_line_cancellation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart' show diningTable, jsonResponse;
import 'main_table_menu_test.dart' show TableMenuApi, openTable;

/// Table API that also answers the line-cancellation read for the table's single order.
class WiredApi extends TableMenuApi {
  final lineReads = <String>[];

  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.endsWith('/line-cancellation')) {
      lineReads.add(request.method);
      return jsonResponse({
        'orderId': 'order-1',
        'sessionId': 'session-1',
        'branchId': 'branch-id',
        'orderCode': 'BK-001',
        'orderStatus': 'Pending',
        'amount': 40000,
        'fingerprint': 'a' * 64,
        'canRequest': true,
        'reasonCode': null,
        'items': [
          {
            'itemId': 'item-1',
            'productName': 'Cà phê',
            'optionsText': null,
            'note': null,
            'quantity': 2,
            'originalQuantity': null,
            'unitPrice': 20000,
          },
        ],
        'operation': null,
      });
    }
    return super.handle(request);
  }
}

void main() {
  testWidgets(
    'the order menu opens the line cancellation screen and sends nothing',
    (tester) async {
      final api = WiredApi();
      await openTable(tester, api);
      await tester.scrollUntilVisible(
        find.byTooltip('Thao tác lượt 1'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Thao tác lượt 1'));
      await tester.pumpAndSettle();
      expect(find.text('Hủy món · hệ thống chưa hỗ trợ'), findsNothing);
      expect(find.text('Hủy bớt món (Bar chưa nhận)'), findsOneWidget);
      await tester.tap(find.text('Hủy bớt món (Bar chưa nhận)'));
      await tester.pumpAndSettle();
      expect(find.byType(MainOrderLineCancellationScreen), findsOneWidget);
      expect(find.text('Cà phê'), findsOneWidget);
      expect(api.lineReads, ['GET']);
      expect(
        api.requests.where(
          (r) => r.method != 'GET' && !r.url.path.endsWith('/login'),
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('adding a round to an open session reuses its known guest count', (
    tester,
  ) async {
    final api = WiredApi();
    await openTable(tester, api);
    await tester.tap(find.text('Gọi thêm món'));
    await tester.pumpAndSettle();
    expect(find.byType(CreateOrderScreen), findsOneWidget);
    // The fixture order says 8 guests; the header must not show 0, which Backend would refuse.
    expect(find.text('8 khách hiện tại'), findsOneWidget);
    expect(find.text('0 khách hiện tại'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('presentation keeps the known guest count and never invents one', () {
    final table = MainDiningTable.fromJson(diningTable(status: 'Occupied'));
    expect(table.presentation(guestCount: 3).guestCount, 3);
    expect(table.presentation().guestCount, 0);
  });
}
