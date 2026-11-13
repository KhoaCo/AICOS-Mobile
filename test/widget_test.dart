import 'package:aicos_mobile/main.dart';
import 'package:aicos_mobile/models/demo_credentials.dart';
import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/order_repository.dart';
import 'package:aicos_mobile/repositories/demo_session_repository.dart';
import 'package:aicos_mobile/repositories/demo_serving_repository.dart';
import 'package:aicos_mobile/repositories/demo_notification_repository.dart';
import 'package:aicos_mobile/repositories/demo_staff_operations_repository.dart';
import 'package:aicos_mobile/repositories/demo_order_change_repository.dart';
import 'package:aicos_mobile/repositories/demo_table_operations_repository.dart';
import 'package:aicos_mobile/repositories/demo_takeaway_order_repository.dart';
import 'package:aicos_mobile/screens/create_order_screen.dart';
import 'package:aicos_mobile/screens/table_detail_screen.dart';
import 'package:aicos_mobile/screens/table_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/create_order/floating_cart_bar.dart';
import 'package:aicos_mobile/widgets/create_order/order_submission_dialog.dart';
import 'package:aicos_mobile/widgets/home/responsive_two_column_wrap.dart';
import 'package:aicos_mobile/widgets/home/bar_order_card.dart';
import 'package:aicos_mobile/widgets/table_detail/order_round_card.dart';
import 'package:aicos_mobile/widgets/billing/payment_method_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    DemoSessionRepository.instance.clear();
    DemoTableRepository.instance.resetDemoData();
    DemoServingRepository.instance.resetDemoData();
    DemoNotificationRepository.instance.resetDemoData();
    DemoOrderChangeRepository.instance.resetDemoData();
    DemoTableOperationsRepository.instance.resetDemoData();
    DemoTakeawayOrderRepository.instance.resetDemoData();
    DemoStaffOperationsRepository.instance.resetDemoData();
  });

  testWidgets('starts at login before opening protected staff screens', (
    tester,
  ) async {
    await tester.pumpWidget(const AicosApp());

    expect(find.text('Đăng nhập ca làm việc'), findsOneWidget);
    expect(find.textContaining('Thu ngân: NV1024'), findsOneWidget);
    expect(find.textContaining('Phục vụ: NV2048'), findsOneWidget);
    expect(find.text('Cần xử lý ngay'), findsNothing);
    expect(find.text('Sơ đồ bàn'), findsNothing);
  });

  testWidgets('redirects protected initial routes to login without a session', (
    tester,
  ) async {
    await tester.pumpWidget(const AicosApp(initialRoute: '/home'));

    expect(find.text('Đăng nhập ca làm việc'), findsOneWidget);
    expect(find.text('Cần xử lý ngay'), findsNothing);
    expect(DemoSessionRepository.instance.hasActiveSession, isFalse);
  });

  testWidgets('shows a safe fallback for an unknown route', (tester) async {
    await tester.pumpWidget(const AicosApp(initialRoute: '/not-found'));

    expect(find.text('Không tìm thấy màn hình'), findsOneWidget);
    expect(find.textContaining('/not-found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders home dashboard without duplicate sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pumpAuthenticatedApp(tester, '/home');
    expect(find.textContaining('AICOS Staff'), findsOneWidget);
    expect(find.text('Đơn QR mới'), findsOneWidget);
    expect(find.text('KHÁCH ORDER QUA QR'), findsWidgets);
    expect(find.text('Cần xử lý ngay'), findsOneWidget);
    expect(find.text('Theo dõi order tại Bar'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Xem đơn').first, 180);
    await tester.tap(find.text('Xem đơn').first);
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết đơn QR'), findsOneWidget);
    expect(find.text('Khách order qua QR'), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();

    expect(find.text('#QR-094 · 1 món'), findsNothing);
    final viewAllQr = find.text('Xem tất cả (3)').first;
    await tester.scrollUntilVisible(viewAllQr, 180);
    await tester.tap(viewAllQr);
    await tester.pumpAndSettle();
    expect(find.text('Tất cả đơn QR (3)'), findsOneWidget);
    expect(find.text('#QR-094 · 1 món'), findsOneWidget);
  });

  testWidgets('quick actions stay responsive at supported Android widths', (
    tester,
  ) async {
    _startDemoAccount('NV2048');
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 900);
      await _pumpAuthenticatedApp(tester, '/home');
      await tester.pump();

      expect(find.text('Thao tác một chạm'), findsOneWidget);
      expect(find.text('Tạo đơn mới'), findsOneWidget);
      expect(find.text('Sơ đồ bàn'), findsWidgets);
      expect(find.text('Món cần phục vụ'), findsOneWidget);
      expect(find.text('Đổi / Gộp bàn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('opens notification center and marks notifications as read', (
    tester,
  ) async {
    DemoNotificationRepository.instance.resetDemoData();
    addTearDown(DemoNotificationRepository.instance.resetDemoData);
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/home');

    await tester.tap(find.text('Thông báo'));
    await tester.pumpAndSettle();
    expect(find.text('Cập nhật vận hành trong ca'), findsOneWidget);
    expect(find.text('Bàn S02 yêu cầu thanh toán'), findsOneWidget);
    expect(find.text('Đọc tất cả'), findsOneWidget);

    await tester.tap(find.text('Đọc tất cả'));
    await tester.pump();
    expect(DemoNotificationRepository.instance.unreadCount, 0);
    expect(tester.takeException(), isNull);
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
    await _pumpAuthenticatedApp(tester, '/home');
    final acceptButton = find.widgetWithText(FilledButton, 'Tiếp nhận').last;
    await tester.ensureVisible(acceptButton);
    await tester.pumpAndSettle();
    await tester.tap(acceptButton);
    await tester.pumpAndSettle();
    expect(find.text('Đã tiếp nhận'), findsOneWidget);
    expect(find.text('Đã tiếp nhận yêu cầu tại bàn S03.'), findsOneWidget);

    await tester.tap(find.text('Bàn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trang chủ'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tiếp nhận'), findsOneWidget);
  });

  testWidgets('home quick actions open filtered operational data', (
    tester,
  ) async {
    _startDemoAccount('NV1024');
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/home');

    await tester.scrollUntilVisible(find.text('Bill chờ thanh toán'), 180);
    await tester.tap(find.text('Bill chờ thanh toán'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bill chờ thanh toán ('), findsOneWidget);
    expect(find.textContaining('Còn '), findsWidgets);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();

    final createOrderAction = find.text('Tạo đơn mới');
    await tester.ensureVisible(createOrderAction);
    await tester.pumpAndSettle();
    await tester.tap(createOrderAction);
    await tester.pumpAndSettle();
    expect(find.text('Trống (14)'), findsOneWidget);
    expect(find.text('S01'), findsOneWidget);
    expect(find.text('S02'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new waiting order appears in the orders screen', (tester) async {
    const order = TableOrderRound(
      code: '#BK-SYNC',
      itemCount: 1,
      barStatus: BarOrderStatus.waiting,
      amount: 35000,
      orderedAt: '17:20',
      items: [
        OrderItem(
          name: 'Phin Sữa Đá',
          quantity: 1,
          unitPrice: 35000,
          options: 'Size M',
          status: OrderItemStatus.waiting,
        ),
      ],
    );
    DemoTableRepository.instance.saveSubmittedOrder(
      tableCode: 'S01',
      guestCount: 2,
      order: order,
    );
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/orders');

    await tester.tap(find.textContaining('Chờ Bar ('));
    await tester.pumpAndSettle();
    expect(find.textContaining('#BK-SYNC'), findsOneWidget);
    expect(
      DemoTableRepository.instance
          .findByCode('S01')!
          .orders
          .any((item) => item.code == '#BK-SYNC'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens and closes ready order detail sheet', (tester) async {
    await _pumpAuthenticatedApp(tester, '/home');
    await tester.tap(find.text('Xem chi tiết món'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết món đã hoàn thành'), findsOneWidget);
    expect(find.text('Chưa thanh toán'), findsOneWidget);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết món đã hoàn thành'), findsNothing);
  });

  testWidgets('limits Bar preview and opens the complete synchronized list', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/home');

    final viewAll = find.byKey(const ValueKey('bar-orders-view-all'));
    await tester.ensureVisible(viewAll);
    await tester.drag(
      find.byKey(const ValueKey('home-dashboard-scroll')),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BarOrderCard), findsNWidgets(2));

    tester.widget<TextButton>(viewAll).onPressed!();
    await tester.pumpAndSettle();
    expect(find.textContaining('Order đang xử lý tại Bar ('), findsOneWidget);
    expect(find.byType(BarOrderCard), findsAtLeast(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('logs in with the local demo account', (tester) async {
    await tester.pumpWidget(const AicosApp());

    expect(find.textContaining('Thu ngân: NV1024'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.tap(find.text('Đăng nhập ca làm việc'));
    await tester.pump();
    expect(find.text('Đang xác thực...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('AICOS Staff · Thu ngân'), findsOneWidget);
  });

  testWidgets('shows the signed-in cashier profile on supported widths', (
    tester,
  ) async {
    _startDemoAccount('NV1024');
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    await _pumpAuthenticatedApp(tester, '/home');
    await tester.tap(find.text('Cá nhân'));
    await tester.pumpAndSettle();

    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pump();

      expect(find.text('Tài khoản và ca làm việc'), findsOneWidget);
      expect(find.text('Thùy Linh'), findsOneWidget);
      expect(find.text('Mã nhân viên · NV1024'), findsOneWidget);
      expect(find.text('Thu ngân'), findsOneWidget);
      expect(find.text('AICOS Coffee · Nguyễn Huệ (Q.1)'), findsOneWidget);
      expect(find.text('Phát hành và in bill'), findsOneWidget);
      expect(find.text('Xác nhận thanh toán'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('confirms logout and returns to login', (tester) async {
    _startDemoAccount('NV1024');
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/profile');

    final logoutAction = find.byKey(const ValueKey('profile-logout-action'));
    await tester.ensureVisible(logoutAction);
    await tester.pumpAndSettle();
    await tester.tap(logoutAction);
    await tester.pumpAndSettle();

    expect(
      find.text('Bạn có chắc muốn đăng xuất khỏi AICOS Staff?'),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Đăng xuất'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Đăng nhập ca làm việc'), findsOneWidget);
    expect(DemoSessionRepository.instance.session, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('navigates to tables and combines search with status filter', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/home');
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

  testWidgets('table operational filters stay responsive on Android widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 860);
      await tester.pumpWidget(
        const MaterialApp(
          home: TableScreen(
            initialOperationalStatus: TableOperationalStatus.preparing,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Vận hành:'), findsOneWidget);
      expect(find.textContaining('Đang pha chế ('), findsOneWidget);
      expect(find.text('S02'), findsOneWidget);
      expect(find.text('Đang pha chế'), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('shows takeaway orders separately from physical tables', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/home');
    await tester.tap(find.text('Bàn'));
    await tester.pumpAndSettle();

    final takeawayFilter = find.text('Mang về (3)');
    await tester.ensureVisible(takeawayFilter);
    await tester.tap(takeawayFilter);
    await tester.pumpAndSettle();

    expect(find.text('MANG VỀ'), findsOneWidget);
    expect(find.text('MV-901'), findsOneWidget);
    expect(find.text('MV-902'), findsOneWidget);
    expect(find.text('MV-903'), findsOneWidget);
    expect(find.text('Bar đã xong'), findsOneWidget);
    expect(find.textContaining('ghế'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('takeaway-order-MV-901')));
    await tester.pumpAndSettle();
    expect(find.text('Đơn mang về MV-901'), findsOneWidget);
    expect(find.textContaining('Mã nhận A12'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows takeaway as a table-map area on supported widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final width in [360.0, 393.0, 430.0]) {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpAuthenticatedApp(tester, '/tables');
      await tester.pump();
      expect(find.text('MANG VỀ'), findsNothing);
      expect(find.text('MV01'), findsNothing);
      await tester.ensureVisible(find.text('Mang về (3)'));
      await tester.tap(find.text('Mang về (3)'));
      await tester.pumpAndSettle();
      expect(find.text('MANG VỀ'), findsOneWidget);
      expect(find.text('MV01'), findsOneWidget);
      expect(find.text('MV02'), findsOneWidget);
      expect(find.text('MV03'), findsOneWidget);
      expect(find.byTooltip('Tạo đơn mang về'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('opens the selected takeaway order from its map tile', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/tables');
    await tester.ensureVisible(find.text('Mang về (3)'));
    await tester.tap(find.text('Mang về (3)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('takeaway-order-MV-902')));
    await tester.pumpAndSettle();

    expect(find.text('Đơn mang về MV-902'), findsOneWidget);
    expect(find.textContaining('Mã nhận A13'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens takeaway creation from the table-map area card', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/tables');
    await tester.ensureVisible(find.text('Mang về (3)'));
    await tester.tap(find.text('Mang về (3)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tạo đơn mang về'));
    await tester.pumpAndSettle();

    expect(find.text('Tạo đơn mang về'), findsOneWidget);
    expect(find.text('Nhận tại quầy · Không giao hàng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('creates a counter-pickup takeaway order from takeaway tab', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/tables');

    await tester.ensureVisible(find.text('Mang về (3)'));
    await tester.tap(find.text('Mang về (3)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tạo đơn mang về'), findsOneWidget);
    await tester.tap(find.byTooltip('Tạo đơn mang về'));
    await tester.pumpAndSettle();

    expect(find.text('Tạo đơn mang về'), findsOneWidget);
    expect(find.text('Nhận tại quầy · Không giao hàng'), findsOneWidget);
    await tester.tap(find.byTooltip('Chọn Phin Sữa Đá Đậm Vị'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Thêm vào giỏ'));
    await tester.tap(find.text('Thêm vào giỏ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem giỏ hàng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận đơn'));
    await tester.pumpAndSettle();

    expect(find.text('Thông tin nhận món'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Anh Nam');
    await tester.tap(find.text('Tiếp tục xác nhận đơn'));
    await tester.pumpAndSettle();
    expect(find.text('Đơn mang về · Nhận tại quầy'), findsOneWidget);
    expect(find.textContaining('Anh Nam'), findsOneWidget);
    await tester.tap(find.text('Xác nhận gửi Bar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(find.text('Đã tạo đơn mang về!'), findsOneWidget);
    expect(find.textContaining('MV-904'), findsOneWidget);
    expect(find.textContaining('Mã nhận A15'), findsOneWidget);
    await tester.tap(find.text('Về danh sách mang về'));
    await tester.pumpAndSettle();
    expect(find.text('MV-904'), findsOneWidget);
    expect(find.text('Mang về (4)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows selected table data and marks a cleaning table vacant', (
    tester,
  ) async {
    _startDemoAccount('NV1024');
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/home');
    await tester.tap(find.text('Bàn'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('S02'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết bàn S02'), findsOneWidget);
    expect(find.text('Tầng trệt'), findsOneWidget);
    expect(find.textContaining('#BK-881'), findsAtLeast(1));
    expect(find.textContaining('#BK-885'), findsAtLeast(1));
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
    expect(find.text('Xem hóa đơn'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Xem hóa đơn'));
    await tester.pumpAndSettle();
    expect(find.text('Hóa đơn phiên bàn'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Công cụ bill Demo'),
      220,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Công cụ bill Demo'));
    await tester.pumpAndSettle();
    expect(find.text('Bill & thanh toán · Bàn S02'), findsOneWidget);
    expect(find.text('Phát hành & in bill'), findsOneWidget);
    expect(find.text('Xác nhận thanh toán'), findsOneWidget);
    expect(find.text('Đóng bill'), findsOneWidget);
    await tester.ensureVisible(find.text('Xác nhận thanh toán'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận thanh toán'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(PaymentMethodSheet),
        matching: find.text('Tiền mặt'),
      ),
      findsOneWidget,
    );
    expect(find.text('QR'), findsOneWidget);
    await tester.tap(find.text('QR'));
    await tester.pumpAndSettle();
    expect(find.text('Tạo yêu cầu thanh toán QR'), findsOneWidget);
    await tester.tap(find.text('Tạo yêu cầu thanh toán QR'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Bill đang chờ Thu ngân xác nhận'),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Thao tác bàn'));
    await tester.pumpAndSettle();
    expect(find.text('Chuyển bàn'), findsOneWidget);
    expect(find.text('Ghép bàn'), findsOneWidget);
    expect(find.text('Tách bill'), findsOneWidget);
    expect(find.text('Điều chỉnh bill'), findsOneWidget);
    expect(
      find.text('Kết thúc phiên (còn bill chưa thanh toán)'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(8, 300));
    await tester.pumpAndSettle();
    expect(find.text('THAO TÁC ĐANG CHỜ XỬ LÝ'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byTooltip('Thao tác lượt 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thao tác lượt 1'));
    await tester.pumpAndSettle();
    expect(find.text('Xem chi tiết'), findsOneWidget);
    expect(find.text('Sửa món (đã khóa)'), findsOneWidget);
    expect(find.text('Hủy order (đã thanh toán)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(8, 300));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Thao tác lượt 2'));
    await tester.tap(find.byTooltip('Thao tác lượt 2'));
    await tester.pumpAndSettle();
    expect(find.text('Yêu cầu sửa món (cần duyệt)'), findsOneWidget);
    expect(find.text('Yêu cầu hủy món (cần duyệt)'), findsOneWidget);
    expect(find.text('Yêu cầu hủy order (cần duyệt)'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Yêu cầu sửa món (cần duyệt)'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa món · #BK-885'), findsOneWidget);
    expect(find.textContaining('Bar đang pha'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Khách muốn giảm ngọt');
    await tester.tap(find.text('Gửi yêu cầu Sửa món'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 yêu cầu sửa/hủy đang chờ'), findsOneWidget);
    expect(find.textContaining('Đã gửi yêu cầu sửa món'), findsOneWidget);
    expect(tester.takeException(), isNull);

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

  testWidgets('waiter can request payment but cannot use cashier actions', (
    tester,
  ) async {
    _startDemoAccount('NV2048');
    addTearDown(DemoSessionRepository.instance.clear);
    await _usePhoneViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const TableDetailScreen(tableCode: 'S02'),
      ),
    );

    expect(find.text('Xem hóa đơn'), findsOneWidget);
    await tester.tap(find.text('Xem hóa đơn'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Công cụ bill Demo'),
      220,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Công cụ bill Demo'));
    await tester.pumpAndSettle();

    expect(find.text('Gửi yêu cầu thanh toán'), findsOneWidget);
    expect(find.text('Phát hành & in bill'), findsNothing);
    expect(find.text('Xác nhận thanh toán'), findsNothing);
    expect(find.text('Đóng bill'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('waiter claims and completes a ready serving task', (
    tester,
  ) async {
    _startDemoAccount('NV2048');
    addTearDown(DemoSessionRepository.instance.clear);
    addTearDown(DemoServingRepository.instance.resetDemoData);
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/home');

    await tester.tap(find.text('Đơn hàng'));
    await tester.pumpAndSettle();
    expect(find.text('Theo dõi & phục vụ món'), findsOneWidget);
    expect(find.text('Nhận phục vụ món'), findsWidgets);

    await tester.tap(find.text('Nhận phục vụ món').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Đã nhận phục vụ'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('Đang phục vụ ('));
    await tester.tap(find.textContaining('Đang phục vụ ('));
    await tester.pumpAndSettle();
    expect(find.text('Người nhận: Minh Anh'), findsOneWidget);
    expect(find.text('Đã phục vụ'), findsOneWidget);

    await tester.tap(find.text('Đã phục vụ'));
    await tester.pumpAndSettle();
    expect(find.text('Xác nhận đã phục vụ?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Đã phục vụ'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Đã cập nhật món được phục vụ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cashier can open serving order details in monitor mode', (
    tester,
  ) async {
    _startDemoAccount('NV1024');
    addTearDown(DemoSessionRepository.instance.clear);
    addTearDown(DemoServingRepository.instance.resetDemoData);
    await _usePhoneViewport(tester);
    await _pumpAuthenticatedApp(tester, '/orders');

    expect(find.text('Xem chi tiết'), findsWidgets);
    expect(find.text('Nhận phục vụ món'), findsNothing);

    await tester.tap(find.text('Xem chi tiết').first);
    await tester.pumpAndSettle();

    expect(find.text('Chi tiết đơn hàng'), findsOneWidget);
    expect(find.text('Mã order'), findsOneWidget);
    expect(find.text('Người tạo'), findsOneWidget);
    expect(find.text('Giờ gọi món'), findsOneWidget);
    expect(find.text('MỐC THỜI GIAN'), findsOneWidget);
    expect(find.text('BILL & THANH TOÁN'), findsOneWidget);
    expect(find.text('Trạng thái'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides occupied-table actions for vacant and cleaning tables', (
    tester,
  ) async {
    await _usePhoneViewport(tester);
    for (final tableCode in ['S01', 'B07']) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: TableDetailScreen(tableCode: tableCode),
        ),
      );
      await tester.pump();
      expect(find.byTooltip('Thao tác bàn'), findsNothing);
      expect(find.text('Gọi thêm món'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('allows direct actions only for an order not sent to Bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: OrderRoundCard(
            index: 0,
            order: const TableOrderRound(
              code: '#DRAFT-1',
              itemCount: 1,
              barStatus: BarOrderStatus.waiting,
              amount: 35000,
              orderedAt: '15:30',
              sentToBar: false,
            ),
            onAction: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Thao tác lượt 1'));
    await tester.pumpAndSettle();
    expect(find.text('Sửa món'), findsOneWidget);
    expect(find.text('Hủy món'), findsOneWidget);
    expect(find.text('Hủy order'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    expect(find.text('1 khách'), findsOneWidget);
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

Future<void> _pumpAuthenticatedApp(
  WidgetTester tester,
  String initialRoute,
) async {
  if (!DemoSessionRepository.instance.hasActiveSession) {
    _startDemoAccount('NV1024');
  }
  await tester.pumpWidget(AicosApp(initialRoute: initialRoute));
}

void _startDemoAccount(String accountCode) {
  final account = DemoCredentials.authenticate(
    account: accountCode,
    password: DemoCredentials.password,
  );
  if (account == null) throw StateError('Missing demo account $accountCode');
  DemoSessionRepository.instance.start(account.toSession());
}
