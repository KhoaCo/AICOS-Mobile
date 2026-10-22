import 'package:aicos_mobile/models/demo_credentials.dart';
import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/repositories/demo_session_repository.dart';
import 'package:aicos_mobile/repositories/demo_table_operations_repository.dart';
import 'package:aicos_mobile/screens/table_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    DemoSessionRepository.instance.clear();
    DemoTableRepository.instance.resetDemoData();
    DemoTableOperationsRepository.instance.resetDemoData();
  });

  testWidgets('table detail operations stay responsive on supported widths', (
    tester,
  ) async {
    final account = DemoCredentials.authenticate(
      account: 'NV1024',
      password: '123456',
    )!;
    DemoSessionRepository.instance.start(account.toSession());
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
      await tester.pump();

      expect(find.text('Chi tiết bàn S02'), findsOneWidget);
      expect(find.byTooltip('Thao tác bàn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
