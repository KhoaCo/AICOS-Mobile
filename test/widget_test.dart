import 'package:aicos_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders home dashboard without duplicate sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const AicosApp());
    expect(find.text('AICOS Staff'), findsOneWidget);
    expect(find.text('Cần xử lý ngay'), findsOneWidget);
    expect(find.text('Theo dõi order tại Bar'), findsOneWidget);
  });

  testWidgets('accepts service request and updates dashboard data', (
    tester,
  ) async {
    await tester.pumpWidget(const AicosApp());
    await tester.tap(find.text('Tiếp nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tiếp nhận'), findsOneWidget);
    expect(find.text('Đã tiếp nhận yêu cầu tại bàn S03.'), findsOneWidget);
  });

  testWidgets('opens and closes ready order detail sheet', (tester) async {
    await tester.pumpWidget(const AicosApp());
    await tester.tap(find.text('Xem chi tiết món'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết món đã hoàn thành'), findsOneWidget);
    expect(find.text('Chưa thanh toán'), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết món đã hoàn thành'), findsNothing);
  });

  testWidgets('logs in with the local demo account', (tester) async {
    await tester.pumpWidget(const AicosApp());
    Navigator.of(
      tester.element(find.byType(Scaffold)),
    ).pushNamed<void>('/login');
    await tester.pumpAndSettle();

    expect(find.text('Tài khoản demo: NV1024 / 123456'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Đăng nhập ca làm việc'));
    await tester.pump();
    expect(find.text('Đang xác thực...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('AICOS Staff'), findsOneWidget);
  });

  testWidgets('navigates to tables and combines search with status filter', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await tester.pumpWidget(const AicosApp());
    await tester.tap(find.text('Bàn'));
    await tester.pumpAndSettle();

    expect(find.text('Sơ đồ bàn'), findsOneWidget);
    expect(find.text('Tất cả (30)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 's01');
    final occupiedFilter = find.text('Có khách (13)');
    await tester.ensureVisible(occupiedFilter);
    await tester.pumpAndSettle();
    await tester.tap(occupiedFilter);
    await tester.pump();
    expect(find.text('Không tìm thấy bàn phù hợp'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 's02');
    await tester.pump();
    expect(find.text('S02'), findsOneWidget);
  });

  testWidgets('shows selected table data and marks a cleaning table vacant', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await tester.pumpWidget(const AicosApp());
    await tester.tap(find.text('Bàn'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('S02'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết bàn S02'), findsOneWidget);
    expect(
      find.textContaining('Bàn S02 · Tầng trệt', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('#BK-881'), findsAtLeast(1));
    expect(find.textContaining('#BK-885'), findsAtLeast(1));
    expect(find.textContaining('#BL-881'), findsAtLeast(1));
    expect(
      find.textContaining('In thành công', findRichText: true),
      findsAtLeast(1),
    );
    expect(
      find.textContaining('Chưa phát hành', findRichText: true),
      findsAtLeast(1),
    );
    expect(
      find.textContaining('Đã thanh toán', findRichText: true),
      findsAtLeast(1),
    );
    expect(
      find.textContaining('Chưa thanh toán', findRichText: true),
      findsAtLeast(1),
    );
    expect(find.text('165.000đ'), findsOneWidget);
    expect(find.text('55.000đ'), findsAtLeast(1));
    expect(find.text('Xác nhận thanh toán'), findsNothing);
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'S04');
    await tester.pump();
    await tester.tap(find.text('Dọn xong'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận dọn xong'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('đã chuyển sang trạng thái Trống'),
      findsOneWidget,
    );
    expect(find.text('Chờ dọn (2)'), findsOneWidget);
  });
}

Future<void> _usePhoneViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
