import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_order_cancellation_screen.dart';
import 'package:aicos_mobile/screens/main_session_discount_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'order_cancellation_test.dart' show CancelApi;
import 'session_discount_test.dart' show DiscountApi;
import 'table_transfer_split_test.dart' show identity, reply;

void main() {
  testWidgets('failed refresh still protects an unsent cancellation reason', (
    tester,
  ) async {
    final api = CancelApi();
    final repo = await api.repository();
    await _open(tester, MainOrderCancellationScreen(repository: repo));
    await tester.enterText(find.byType(TextField), 'Khách đổi ý');
    api.offline = true;
    await tester.tap(find.text('Tải lại trạng thái'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();
    api.offline = false;
    await tester.tap(find.text('Tải lại trạng thái'));
    await tester.pumpAndSettle();
    expect(find.text('Khách đổi ý'), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets('acknowledged cancellation does not warn about an unsent draft', (
    tester,
  ) async {
    final api = CancelApi();
    final repo = await api.repository();
    await _open(tester, MainOrderCancellationScreen(repository: repo));
    await tester.enterText(find.byType(TextField), 'Khách đổi ý');
    await tester.tap(find.text('Yêu cầu hủy đơn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yêu cầu hủy'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsNothing);
    expect(find.text('Mở thao tác'), findsOneWidget);
    expect(api.writes, hasLength(1));
  });

  for (final cancellation in [true, false]) {
    testWidgets(
      '${cancellation ? 'cancellation' : 'discount'} dependency outage is not a feature-disabled error',
      (tester) async {
        final operations = MainOperationsRepository(
          await identity(
            (_) async => reply({'errorCode': 'dependency_unavailable'}, 503),
          ),
        );
        await _open(
          tester,
          cancellation
              ? MainOrderCancellationScreen(
                  repository: operations.orderCancellation(
                    'order-id',
                    'session-1',
                    'branch-id',
                  ),
                )
              : MainSessionDiscountScreen(
                  repository: operations.sessionDiscount(
                    'session-1',
                    'branch-id',
                  ),
                ),
        );
        expect(
          find.text('Hệ thống đang gặp sự cố. Vui lòng thử lại sau.'),
          findsOneWidget,
        );
        expect(find.textContaining('chưa bật'), findsNothing);
        expect(find.byType(TextField), findsNothing);
      },
    );
  }

  for (final width in [360.0, 393.0, 430.0]) {
    for (final cancellation in [true, false]) {
      testWidgets(
        '${cancellation ? 'cancellation' : 'discount'} at $width with large text and keyboard',
        (tester) async {
          final screen = cancellation
              ? MainOrderCancellationScreen(
                  repository: await CancelApi().repository(),
                )
              : MainSessionDiscountScreen(
                  repository: await DiscountApi().repository(),
                );
          await _open(tester, screen, width: width, textScale: 2);
          expect(tester.takeException(), isNull);
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pumpAndSettle();
          final field = find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.labelText ==
                    (cancellation ? 'Lý do hủy cả đơn' : 'Mức giảm'),
          );
          await tester.scrollUntilVisible(
            field,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(field.hitTestable(), findsOneWidget);
          await tester.tap(field);
          await tester.enterText(field, cancellation ? 'Khách đổi ý' : '10000');
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}

Future<void> _open(
  WidgetTester tester,
  Widget screen, {
  double width = 393,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 850);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => screen),
            ),
            child: const Text('Mở thao tác'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở thao tác'));
  await tester.pumpAndSettle();
}
