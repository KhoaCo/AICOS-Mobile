import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/serving/main_order_detail_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/main_operations_fixtures.dart';

void main() {
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('order detail long content and larger text fit $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final order = MainOrder.fromJson({
        ...mainOrder(),
        'cashierName': 'Nguyễn Thùy Linh',
        'note': 'Khách ngồi tầng trệt, giao món đúng bàn.',
        'items': [
          {
            'productName': 'Bạc xỉu cỡ lớn cùng bánh mì và phần topping thêm',
            'quantity': 2,
            'unitPrice': 35000,
            'totalPrice': 70000,
            'note': 'Để riêng topping, ít sữa, kiểm tra mã bàn trước khi giao.',
            'options': [
              {'groupName': 'Đường', 'name': '50%'},
              {'groupName': 'Đá', 'name': 'Ít đá'},
              {
                'groupName': 'Topping',
                'name': 'Thạch cà phê và kem sữa để riêng',
              },
            ],
          },
        ],
        'finalAmount': 70000,
      });
      var delivered = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 900),
              textScaler: const TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: MainOrderDetailView(
                order: order,
                payments: const [],
                busy: false,
                error: null,
                onDeliver: () => delivered++,
                onRefresh: () async {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Đơn: Sẵn sàng phục vụ'), findsOneWidget);
      expect(
        find.text('Thanh toán: Chưa xác minh hóa đơn phiên'),
        findsOneWidget,
      );
      expect(find.text('Người gọi món: Nguyễn Thùy Linh'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Xác nhận đã giao món'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Xác nhận đã giao món'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận đã giao món'));
      await tester.pumpAndSettle();
      expect(delivered, 1);
      expect(find.text('Thanh toán QR'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('initial load failure has retry without fake order or actions', (
    tester,
  ) async {
    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MainOrderDetailView(
            order: null,
            payments: const [],
            busy: false,
            error: 'Không tải được đơn.',
            onDeliver: null,
            onRefresh: () async {
              refreshed++;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Thử tải lại'));
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(find.text('Xác nhận đã giao món'), findsNothing);
    expect(find.text('Tổng tiền đơn hàng'), findsNothing);
  });
}
