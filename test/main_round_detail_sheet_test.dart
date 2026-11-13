import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/table_detail/order_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_table_detail_screen.dart';
import 'package:aicos_mobile/screens/main_order_detail_screen.dart';
import 'package:http/testing.dart';
import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show repository, authResponse;

TableOrderRound round() => const TableOrderRound(
  code: 'BK-881',
  itemCount: 2,
  barStatus: BarOrderStatus.completed,
  amount: 70000,
  orderedAt: '14:15',
  orderedBy: 'Nguyễn Thùy Linh',
  items: [
    OrderItem(
      name: 'Bạc xỉu thêm thạch cà phê để riêng cho khách',
      quantity: 2,
      unitPrice: 35000,
      options: 'Size M · 50% đường · Ít đá',
      status: OrderItemStatus.ready,
    ),
  ],
);

void main() {
  testWidgets(
    'table API opens original sheet before explicit order processing',
    (tester) async {
      var orderReads = 0;
      final identity = repository(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/login')) return authResponse();
          expectSync(request.method, 'GET');
          if (path.endsWith('/dining-tables/table-1')) {
            return jsonResponse(diningTable(status: 'Occupied'));
          }
          if (path.endsWith('/sessions')) {
            return jsonResponse([
              {
                'id': 'session-1',
                'tableId': 'table-1',
                'tableCode': 'S01',
                'openedAtUtc': '2026-11-12T07:15:00Z',
                'due': 20000,
              },
            ]);
          }
          if (path.endsWith('/bill')) {
            return jsonResponse({
              'total': 20000,
              'due': 20000,
              'orders': [
                {...mainOrder(), 'orderId': 'order-1'},
              ],
            });
          }
          if (path.endsWith('/display-names')) return jsonResponse([]);
          if (path == '/api/v1/orders/order-1') {
            orderReads++;
            return jsonResponse(mainOrder());
          }
          if (path.contains('/transactions/')) return jsonResponse([]);
          if (path.endsWith('/settlement')) return jsonResponse({}, 404);
          throw StateError('Unexpected read $path');
        }),
      );
      await identity.login('cashier', 'secret');
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainTableDetailScreen(
            table: MainDiningTable.fromJson(diningTable(status: 'Occupied')),
            branchName: 'Hồ Con Rùa (Q.3)',
            repository: MainOperationsRepository(identity),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Hồ Con Rùa (Q.3)'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Xem hóa đơn'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.scrollUntilVisible(
        find.byTooltip('Thao tác lượt 1'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byTooltip('Thao tác lượt 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xem chi tiết'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderDetailSheet), findsOneWidget);
      expect(find.text('Chi tiết BK-001'), findsOneWidget);
      expect(find.byType(MainOrderDetailScreen), findsNothing);
      expect(
        orderReads,
        1,
      ); // Optional persisted guest note for the table header.
      await tester.tap(find.text('Mở xử lý đơn hàng'));
      await tester.pumpAndSettle();
      expect(find.byType(MainOrderDetailScreen), findsOneWidget);
      expect(orderReads, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'API round reuses demo sheet without inventing history at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var opened = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: OrderDetailSheet(
                roundNumber: 2,
                order: round(),
                history: const [],
                backendReadOnly: true,
                onOpenOrder: () => opened++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Chi tiết BK-881'), findsOneWidget);
        expect(find.text('Lượt 2'), findsOneWidget);
        expect(find.text('DANH SÁCH MÓN'), findsOneWidget);
        expect(find.text('Nguyễn Thùy Linh'), findsOneWidget);
        expect(find.text('Chưa có dữ liệu thời điểm'), findsNWidgets(2));
        expect(find.text('Chưa có thao tác sửa hoặc hủy.'), findsNothing);
        expect(find.text('Theo trạng thái đơn'), findsOneWidget);
        await tester.tap(find.text('Mở xử lý đơn hàng'));
        await tester.pumpAndSettle();
        expect(opened, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'demo defaults preserve original missing time and history labels',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OrderDetailSheet(
              roundNumber: 1,
              order: round(),
              history: const [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chưa gửi'), findsOneWidget);
      expect(find.text('Chưa hoàn tất'), findsOneWidget);
      expect(find.text('Chưa có thao tác sửa hoặc hủy.'), findsOneWidget);
      expect(find.text('Mở xử lý đơn hàng'), findsNothing);
    },
  );
}
