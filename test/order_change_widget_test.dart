import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/repositories/demo_order_change_repository.dart';
import 'package:aicos_mobile/screens/table_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    DemoTableRepository.instance.resetDemoData();
    DemoOrderChangeRepository.instance.resetDemoData();
  });

  testWidgets('order detail sheet stays responsive on supported widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 860);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const TableDetailScreen(tableCode: 'S02'),
        ),
      );
      await tester.ensureVisible(find.byTooltip('Thao tác lượt 2'));
      await tester.tap(find.byTooltip('Thao tác lượt 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xem chi tiết'));
      await tester.pumpAndSettle();

      expect(find.text('Chi tiết #BK-885'), findsOneWidget);
      expect(find.text('DANH SÁCH MÓN'), findsOneWidget);
      expect(find.text('LỊCH SỬ SỬA / HỦY'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();
    }
  });
}
