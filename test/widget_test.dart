import 'package:aicos_mobile/main.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/mock_order_repository.dart';
import 'package:aicos_mobile/screens/create_order_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/create_order/floating_cart_bar.dart';
import 'package:aicos_mobile/widgets/create_order/order_submission_dialog.dart';
import 'package:aicos_mobile/widgets/home/responsive_two_column_wrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts at login before opening protected staff screens', (
    tester,
  ) async {
    await tester.pumpWidget(const AicosApp());

    expect(find.text('Đăng nhập ca làm việc'), findsOneWidget);
    expect(find.text('Tài khoản demo: NV1024 / 123456'), findsOneWidget);
    expect(find.text('Cần xử lý ngay'), findsNothing);
    expect(find.text('Sơ đồ bàn'), findsNothing);
  });

  testWidgets('renders home dashboard without duplicate sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const AicosApp(initialRoute: '/home'));
    expect(find.text('AICOS Staff'), findsOneWidget);
    expect(find.text('Cần xử lý ngay'), findsOneWidget);
    expect(find.text('Theo dõi order tại Bar'), findsOneWidget);
  });

  testWidgets('quick actions stay responsive at supported Android widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(const AicosApp(initialRoute: '/home'));
      await tester.pump();

      expect(find.text('Thao tác một chạm'), findsOneWidget);
      expect(find.text('Tạo đơn mới'), findsOneWidget);
      expect(find.text('Sơ đồ bàn'), findsWidgets);
      expect(find.text('Xem món đã xong'), findsOneWidget);
      expect(find.text('Đổi / Gộp bàn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('responsive wrap never creates a negative item width', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 0,
            child: ResponsiveTwoColumnWrap(children: [SizedBox(), SizedBox()]),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('accepts service request and updates dashboard data', (
    tester,
  ) async {
    await tester.pumpWidget(const AicosApp(initialRoute: '/home'));
    await tester.tap(find.text('Tiếp nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tiếp nhận'), findsOneWidget);
    expect(find.text('Đã tiếp nhận yêu cầu tại bàn S03.'), findsOneWidget);
  });

  testWidgets('opens and closes ready order detail sheet', (tester) async {
    await tester.pumpWidget(const AicosApp(initialRoute: '/home'));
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
    await tester.pumpWidget(const AicosApp(initialRoute: '/home'));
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
    await tester.pumpWidget(const AicosApp(initialRoute: '/home'));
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

  testWidgets('creates an order and opens synchronized table detail', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CreateOrderScreen(tableCode: 'S06'),
      ),
    );

    expect(find.text('Tạo đơn mới'), findsOneWidget);
    expect(find.text('1 / 2 khách'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField).first, 'tra sen');
    await tester.pump();
    expect(find.text('Trà Sen Vàng Hạt Sen'), findsOneWidget);

    await tester.tap(find.byTooltip('Xóa tìm kiếm món'));
    await tester.pump();
    await tester.tap(find.byTooltip('Chọn Phin Sữa Đá Đậm Vị'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Thêm vào giỏ'));
    await tester.tap(find.text('Thêm vào giỏ'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Xem giỏ hàng'), findsOneWidget);
    expect(tester.getSize(find.byType(FloatingCartBar)).height, lessThan(120));
    await tester.tap(find.text('Xem giỏ hàng'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Xác nhận đơn'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận gửi Bar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Đang gửi order đến Bar...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Đã tạo đơn thành công!'), findsOneWidget);
    expect(find.text('Chờ Bar'), findsOneWidget);
    expect(find.text('Chưa phát hành'), findsOneWidget);
    await tester.tap(find.text('Xem chi tiết bàn'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Chi tiết bàn S06'), findsOneWidget);
    expect(find.textContaining('#BK-'), findsAtLeast(1));
    expect(find.textContaining('Chờ Bar'), findsAtLeast(1));
    expect(find.textContaining('Chưa phát hành'), findsAtLeast(1));
  });

  testWidgets('renders customization details at 393px and 430px', (
    tester,
  ) async {
    for (final width in [393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 860);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const CreateOrderScreen(tableCode: 'S01'),
        ),
      );
      await tester.tap(find.byTooltip('Chọn Phin Sữa Đá Đậm Vị'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn Kích Cỡ (Size)'), findsOneWidget);
      expect(find.text('Lượng đường'), findsOneWidget);
      expect(find.text('Lượng đá'), findsOneWidget);
      await tester.tap(find.text('Topping & Thêm món'));
      await tester.pumpAndSettle();
      expect(find.text('GỢI Ý PHÙ HỢP NHẤT VỚI MÓN NÀY'), findsOneWidget);
      expect(find.text('CÁC TOPPING KHÁC'), findsOneWidget);
      expect(find.text('Khuyên dùng'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Đóng tùy chỉnh'));
      await tester.pumpAndSettle();
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('submission dialog exposes loading failure retry and success', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: OrderSubmissionDialog(
            submit: () async {
              attempts++;
              await Future<void>.delayed(const Duration(milliseconds: 100));
              if (attempts == 1) {
                throw const OrderSubmissionException('KDS đang mất kết nối.');
              }
              return const OrderSubmissionResult(
                orderCode: '#BK-999',
                tableCode: 'S01',
              );
            },
            onViewDetails: (_) {},
            onBackToTables: (_) {},
            onCloseFailure: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Đang gửi order đến Bar...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('Gửi đơn thất bại'), findsOneWidget);
    expect(find.text('Thử gửi lại ngay'), findsOneWidget);
    expect(find.text('Đóng & kiểm tra giỏ'), findsOneWidget);

    await tester.tap(find.text('Thử gửi lại ngay'));
    await tester.pump();
    expect(find.text('Đang gửi order đến Bar...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(find.text('Đã tạo đơn thành công!'), findsOneWidget);
    expect(find.textContaining('#BK-999', findRichText: true), findsOneWidget);
    expect(find.text('Chưa phát hành'), findsOneWidget);
  });
}

Future<void> _usePhoneViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
