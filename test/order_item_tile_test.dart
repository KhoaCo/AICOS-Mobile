import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/table_detail/order_item_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'framed item separates quantity and snapshot prices at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const item = OrderItem(
          name: 'Cà phê sữa đá thêm kem và trân châu đường đen',
          quantity: 12,
          unitPrice: 45000,
          options: 'Size L · Đường 50% · Ít đá · Kem phô mai · Trân châu',
          note: 'Để topping riêng, không ống hút',
          status: OrderItemStatus.ready,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
              child: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: OrderItemTile(
                    item: item,
                    lineNumber: 2,
                    orderCode: 'OD-1048',
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text(item.name), findsOneWidget);
        expect(find.text('Món 2 · OD-1048'), findsOneWidget);
        expect(find.text(item.options), findsOneWidget);
        expect(find.text('Ghi chú: ${item.note}'), findsOneWidget);
        expect(find.text('Số lượng'), findsOneWidget);
        expect(find.text('×12'), findsOneWidget);
        expect(find.text('Đơn giá'), findsOneWidget);
        expect(find.text('45.000đ'), findsOneWidget);
        expect(find.text('Thành tiền'), findsOneWidget);
        expect(find.text('540.000đ'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Số lượng')).dy,
          tester.getTopLeft(find.text('Đơn giá')).dy,
        );
        expect(
          tester.getTopLeft(find.text('Đơn giá')).dy,
          tester.getTopLeft(find.text('Thành tiền')).dy,
        );
        expect(
          tester.getTopLeft(find.text('×12')).dy,
          tester.getTopLeft(find.text('45.000đ')).dy,
        );
        expect(
          tester.getTopLeft(find.text('45.000đ')).dy,
          tester.getTopLeft(find.text('540.000đ')).dy,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
