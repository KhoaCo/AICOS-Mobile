import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/screens/main_table_detail_screen.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/table_detail/table_served_items.dart';
import 'package:aicos_mobile/widgets/table_detail/table_session_history.dart';
import 'package:aicos_mobile/widgets/table_detail/table_session_progress.dart';
import 'package:aicos_mobile/widgets/table_detail/table_session_tabs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'main_table_session_upgrade_test.dart' show TableApi;

const servedItem = OrderItem(
  name: 'Ly đã giao',
  quantity: 1,
  unitPrice: 20000,
  options: 'Size L · Đường 50% · Ít đá',
  status: OrderItemStatus.served,
);
const readyItem = OrderItem(
  name: 'Ly chưa giao',
  quantity: 1,
  unitPrice: 20000,
  options: 'Size L · Đường 70%',
  status: OrderItemStatus.ready,
);

TableModel sessionTable(List<OrderItem> items) => TableModel(
  code: 'S02',
  area: TableArea.groundFloor,
  status: TableStatus.occupied,
  seatCount: 4,
  guestCount: 8,
  description: '',
  activeSessionId: 'session-1',
  startedAt: DateTime(2026, 11, 13, 9, 10),
  orders: [
    TableOrderRound(
      code: 'BK-001',
      itemCount: items.length,
      barStatus: BarOrderStatus.completed,
      amount: 40000,
      orderedAt: '09:16',
      items: items,
      createdAt: DateTime(2026, 11, 13, 9, 16),
      readyAt: DateTime(2026, 11, 13, 9, 20),
    ),
  ],
);

void main() {
  testWidgets('barista can read the session bill without cashier controls', (
    tester,
  ) async {
    final api = TableApi()..role = 'Barista';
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
    expect(find.text('Gọi thêm món'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Thanh toán'), findsNothing);
    expect(find.byTooltip('Thao tác bàn'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Xem hóa đơn'));
    await tester.pumpAndSettle();
    expect(find.byType(SessionBillDetailScreen), findsOneWidget);
    expect(find.text('Tiền mặt'), findsNothing);
    expect(find.text('Thanh toán QR'), findsNothing);
    expect(find.text('In tạm tính'), findsNothing);
    expect(find.text('Kết thúc phiên phục vụ'), findsNothing);
    expect(api.writes, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'progress respects prepayment independently of serving and closing',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TableSessionProgress(
              table: sessionTable([servedItem, readyItem]),
              paid: 40000,
              due: 0,
              paymentVerified: true,
            ),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel(RegExp('Thanh toán: hoàn thành')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Phục vụ: đang thực hiện')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Đóng phiên: chưa có xác nhận')),
        findsOneWidget,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TableSessionProgress(
              table: sessionTable([servedItem]),
              paid: 0,
              due: 20000,
              paymentVerified: true,
            ),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel(RegExp('Phục vụ: hoàn thành')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('Thanh toán: chưa có xác nhận')),
        findsOneWidget,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TableSessionProgress(
              table: sessionTable([servedItem]),
              paid: 40000,
              due: 0,
            ),
          ),
        ),
      );
      expect(
        find.bySemanticsLabel(RegExp('Thanh toán: chưa có xác nhận')),
        findsOneWidget,
      );
      semantics.dispose();
    },
  );

  testWidgets(
    'served filter excludes unserved and unknown items without grouping customizations',
    (tester) async {
      final table = sessionTable([
        servedItem,
        readyItem,
        const OrderItem(
          name: 'Chưa rõ',
          quantity: 1,
          unitPrice: 20000,
          options: '',
          status: OrderItemStatus.served,
          statusKnown: false,
        ),
      ]);
      expect(table.orders.single.fullyServed, isFalse);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TableServedItems(table: table)),
        ),
      );
      expect(find.text('Ly đã giao ×1'), findsOneWidget);
      expect(find.textContaining('Đường 50%'), findsOneWidget);
      expect(find.textContaining('Ly chưa giao'), findsNothing);
      expect(find.textContaining('Chưa rõ'), findsNothing);
    },
  );

  testWidgets(
    'history uses timestamps only, no fabricated payment or serving events',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TableSessionHistory(table: sessionTable([readyItem])),
          ),
        ),
      );
      expect(find.text('Mở phiên bàn'), findsOneWidget);
      expect(find.text('Tạo đơn BK-001'), findsOneWidget);
      expect(find.text('Hoàn thành pha chế BK-001'), findsOneWidget);
      expect(find.textContaining('Xác nhận phục vụ BK-001'), findsNothing);
      expect(find.text('Thanh toán'), findsNothing);
    },
  );

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'reference layout tabs and bill navigation at $width with larger text',
      (tester) async {
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = TableApi()..delivered = true;
        final seed = await api.details();
        addTearDown(seed.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(1.3)),
              child: child!,
            ),
            home: MainTableDetailScreen(
              table: seed.diningTable,
              repository: seed.source,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tiến trình phiên bàn'), findsOneWidget);
        final servedTab = find.descendant(
          of: find.byType(TableSessionTabs),
          matching: find.text('Đã phục vụ'),
        );
        await tester.ensureVisible(servedTab);
        await tester.tap(servedTab);
        await tester.pumpAndSettle();
        expect(find.text('Cà phê thử nghiệm ×1'), findsOneWidget);
        await tester.tap(find.text('Lịch sử'));
        await tester.pumpAndSettle();
        expect(find.text('Tạo đơn BK-001'), findsOneWidget);
        expect(find.text('Xác nhận phục vụ BK-001'), findsOneWidget);
        await tester.tap(find.text('Đơn hàng (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, 'Thanh toán'));
        await tester.pumpAndSettle();
        expect(find.byType(SessionBillDetailScreen), findsOneWidget);
        expect(find.text('Hóa đơn phiên bàn'), findsOneWidget);
        final route = tester.widget<SessionBillDetailScreen>(
          find.byType(SessionBillDetailScreen),
        );
        expect(route.paymentRequested, isTrue);
        api.session = 'replacement-session';
        await route.repository.refresh();
        await tester.pumpAndSettle();
        expect(find.textContaining('Phiên bàn đã thay đổi'), findsOneWidget);
        expect(find.text('Thanh toán QR'), findsNothing);
        expect(api.writes, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
