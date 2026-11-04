import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/mock_order_repository.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/create_order/create_order_header.dart';
import 'package:aicos_mobile/widgets/create_order/guest_count_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'two-seat table allows typing twelve guests and incrementing further',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [360.0, 393.0, 430.0]) {
        tester.view.physicalSize = Size(width, 850);
        var count = 2;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: StatefulBuilder(
              builder: (_, setState) => Scaffold(
                body: CreateOrderHeader(
                  table: const TableModel(
                    code: 'S01',
                    area: TableArea.groundFloor,
                    status: TableStatus.vacant,
                    seatCount: 2,
                    description: 'Tầng trệt',
                  ),
                  guestCount: count,
                  onBack: () {},
                  onGuestChanged: (value) => setState(() => count = value),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byTooltip('Tăng số khách'));
        await tester.pump();
        expect(count, 3);
        await tester.tap(
          find.descendant(
            of: find.byType(GuestCountSelector),
            matching: find.byType(TextButton),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField), '12');
        await tester.tap(find.text('Xác nhận'));
        await tester.pumpAndSettle();
        expect(count, 12);
        expect(find.text('12 khách'), findsOneWidget);
        await tester.tap(find.byTooltip('Tăng số khách'));
        await tester.pump();
        expect(count, 13);
        expect(tester.takeException(), isNull, reason: '$width');
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('empty or zero guest input cannot be saved; cancel keeps count', (
    tester,
  ) async {
    var count = 1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GuestCountSelector(
            value: 1,
            onChanged: (value) => count = value,
          ),
        ),
      ),
    );
    final decrease = tester.widget<IconButton>(
      find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Giảm số khách',
      ),
    );
    expect(decrease.onPressed, isNull);
    await tester.tap(
      find.descendant(
        of: find.byType(GuestCountSelector),
        matching: find.byType(TextButton),
      ),
    );
    await tester.pumpAndSettle();
    for (final text in ['', '0']) {
      await tester.enterText(find.byType(TextFormField), text);
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nhập số khách là số nguyên lớn hơn 0.'),
        findsOneWidget,
      );
      expect(count, 1);
    }
    await tester.enterText(find.byType(TextFormField), '25');
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();
    expect(count, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('demo submission persists guest count above table capacity', () async {
    final tables = DemoTableRepository.instance;
    tables.resetDemoData();
    addTearDown(tables.resetDemoData);
    final table = tables.tables.firstWhere(
      (table) => table.status == TableStatus.vacant,
    );
    final controller = CreateOrderController();
    addTearDown(controller.dispose);
    final product = controller.filteredProducts.first;
    final count = table.seatCount + 10;
    await MockOrderRepository(tables: tables).submit(
      tableCode: table.code,
      guestCount: count,
      items: [
        CartItem(
          id: 'test-item',
          product: product,
          size: product.sizes.first,
          toppings: const [],
          quantity: 1,
        ),
      ],
      requestId: 'above-capacity-test',
    );
    expect(tables.findByCode(table.code)!.guestCount, count);
  });
}
