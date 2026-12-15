import 'package:aicos_mobile/screens/main_split_bill_screen.dart';
import 'package:aicos_mobile/screens/main_table_detail_screen.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'session_bill_backend_integration_test.dart' show SessionBillApi;
import 'table_transfer_split_test.dart' show splitPlan;

class TableMenuApi extends SessionBillApi {
  final requests = <http.Request>[];
  int splitStatus = 200;

  @override
  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    if (request.url.path.endsWith('/manual-discount') ||
        request.url.path.endsWith('/seating-link')) {
      return jsonResponse({}, 503);
    }
    if (request.url.path.endsWith('/split-plan')) {
      return jsonResponse({...splitPlan(), 'billId': 'bill-1'}, splitStatus);
    }
    return super.handle(request);
  }
}

Future<void> openTable(WidgetTester tester, TableMenuApi api) async {
  final details = await api.details();
  addTearDown(details.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MainTableDetailScreen(
        table: details.diningTable,
        repository: details.source,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> menu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Thao tác bàn'));
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('table menu explains unsupported money operations at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = TableMenuApi();
      await openTable(tester, api);
      await menu(tester);
      expect(find.text('Chuyển bàn'), findsWidgets);
      expect(find.text('Tách bill · Nhóm nháp'), findsOneWidget);
      await tester.tap(find.textContaining('Giảm giá / điều chỉnh bill'));
      await tester.pumpAndSettle();
      expect(find.text('Giảm giá hóa đơn'), findsOneWidget);
      expect(find.textContaining('Chưa thay đổi hóa đơn'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await menu(tester);
      await tester.tap(find.text('Ghép bàn · Giữ hóa đơn riêng'));
      await tester.pumpAndSettle();
      expect(find.text('Ghép bàn chưa được bật'), findsOneWidget);
      expect(
        api.requests.where(
          (r) => r.method != 'GET' && !r.url.path.endsWith('/login'),
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final status in [200, 503]) {
    testWidgets(
      'table split opens verified draft or reports disabled: $status',
      (tester) async {
        final api = TableMenuApi()..splitStatus = status;
        await openTable(tester, api);
        await menu(tester);
        await tester.tap(find.text('Tách bill · Nhóm nháp'));
        await tester.pumpAndSettle();
        expect(find.byType(MainSplitBillScreen), findsOneWidget);
        expect(
          api.requests.where((r) => r.url.path.endsWith('/split-plan')),
          hasLength(1),
        );
        if (status == 503) {
          expect(
            find.text('Hệ thống chưa bật quản lý nhóm thanh toán.'),
            findsOneWidget,
          );
          expect(
            tester
                .widget<FilledButton>(
                  find.widgetWithText(FilledButton, 'Lưu phân bổ'),
                )
                .onPressed,
            isNull,
          );
        } else {
          expect(find.text('Thêm nhóm'), findsOneWidget);
        }
        expect(api.commands, isEmpty);
        expect(api.writes, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('end session menu opens authoritative bill without closing it', (
    tester,
  ) async {
    final api = TableMenuApi();
    await openTable(tester, api);
    await menu(tester);
    await tester.tap(find.text('Kết thúc phiên phục vụ'));
    await tester.pumpAndSettle();
    expect(find.byType(SessionBillDetailScreen), findsOneWidget);
    expect(api.commands, isEmpty);
    expect(api.writes, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('non-counter role does not get table operation menu', (
    tester,
  ) async {
    final api = TableMenuApi()..role = 'Barista';
    await openTable(tester, api);
    expect(find.byTooltip('Thao tác bàn'), findsNothing);
    expect(api.commands, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
