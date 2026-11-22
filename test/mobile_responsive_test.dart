import 'package:aicos_mobile/models/demo_credentials.dart';
import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/repositories/demo_authentication_repository.dart';
import 'package:aicos_mobile/repositories/demo_session_repository.dart';
import 'package:aicos_mobile/repositories/demo_staff_operations_repository.dart';
import 'package:aicos_mobile/screens/bill_payment_screen.dart';
import 'package:aicos_mobile/screens/create_order_screen.dart';
import 'package:aicos_mobile/screens/home_screen.dart';
import 'package:aicos_mobile/screens/login_screen.dart';
import 'package:aicos_mobile/screens/notifications_screen.dart';
import 'package:aicos_mobile/screens/orders_screen.dart';
import 'package:aicos_mobile/screens/profile_screen.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/screens/table_detail_screen.dart';
import 'package:aicos_mobile/screens/table_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/screens/main_barista_screen.dart';
import 'package:aicos_mobile/screens/barista_ticket_screen.dart';
import 'package:aicos_mobile/screens/cashier_overview_screen.dart';
import 'package:aicos_mobile/screens/main_cashier_shift_screen.dart';
import 'package:aicos_mobile/widgets/cashier/cashier_home_dashboard.dart';
import 'package:aicos_mobile/widgets/tables/main_table_map_view.dart';
import 'package:aicos_mobile/widgets/billing/customer_receipt_preview.dart';
import 'package:aicos_mobile/widgets/create_order/product_customization_sheet.dart';
import 'package:aicos_mobile/repositories/mock_product_repository.dart';
import 'package:aicos_mobile/screens/takeaway_qr_payment_screen.dart';
import 'package:aicos_mobile/screens/session_qr_payment_screen.dart';
import 'package:aicos_mobile/screens/main_backend_account_screen.dart';
import 'package:aicos_mobile/screens/main_staff_screen.dart';
import 'package:aicos_mobile/controllers/main_staff_controller.dart';
import 'package:aicos_mobile/controllers/create_order_controller.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/widgets/create_order/cart_bottom_sheet.dart';
import 'package:aicos_mobile/widgets/create_order/floating_cart_bar.dart';
import 'package:aicos_mobile/widgets/serving/main_order_detail_view.dart';
import 'package:aicos_mobile/config/main_backend_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'session_bill_detail_screen_test.dart'
    show BillSource, amounts, billTable;
import 'cashier_dashboard_test.dart' show dashboard;
import 'barista_workflow_test.dart' show BaristaApi;
import 'main_table_map_parity_test.dart' show area;
import 'customer_receipt_k80_test.dart' show paidReceipt;
import 'main_product_options_ui_test.dart' show apiProduct;
import 'takeaway_qr_payment_test.dart' show QrApi;
import 'session_qr_payment_screen_test.dart' show qrBill;
import 'session_bill_backend_integration_test.dart' show SessionBillApi;
import 'fixtures/main_operations_fixtures.dart' show mainOrder, jsonResponse;
import 'main_identity_repository_test.dart' show repository;

const _viewports = <({String name, Size size, double scale})>[
  (name: 'small phone', size: Size(320, 568), scale: 1),
  (name: 'Android 360', size: Size(360, 640), scale: 1),
  (name: 'Android 393', size: Size(393, 852), scale: 1.3),
  (name: 'Android 360 large text', size: Size(360, 640), scale: 2),
  (name: 'large text phone', size: Size(430, 932), scale: 2),
  (name: 'small landscape', size: Size(568, 320), scale: 1.3),
  (name: 'landscape large text', size: Size(844, 390), scale: 2),
  (name: 'tablet', size: Size(800, 1280), scale: 1.3),
  (name: 'small tablet', size: Size(600, 960), scale: 1),
  (name: 'landscape tablet', size: Size(1280, 800), scale: 2),
];

void main() {
  for (final viewport in _viewports) {
    for (final screen in [
      'login',
      'API login',
      'home',
      'tables',
      'orders',
      'notifications',
      'profile',
      'create order',
      'table detail',
      'session bill',
      'cash payment',
      'cashier home',
      'cashier overview',
      'cashier shift',
      'barista',
      'barista ticket',
      'API table map',
      'receipt',
      'customization',
      'API customization',
      'takeaway QR',
      'session QR',
      'cart',
      'floating cart',
      'API order detail',
      'API profile',
      'main staff',
      'takeaway create',
    ]) {
      testWidgets('$screen adapts to ${viewport.name}', (tester) async {
        tester.view.physicalSize = viewport.size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        final onError = FlutterError.onError!;
        FlutterError.onError = (details) {
          debugPrint(details.toString());
          onError(details);
        };
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          FlutterError.onError = onError;
        });
        final account = DemoCredentials.authenticate(
          account: DemoCredentials.account,
          password: DemoCredentials.password,
        )!;
        DemoSessionRepository.instance.start(account.toSession());
        final source = BillSource(billTable());
        final loginIdentity = screen.endsWith('login')
            ? repository(
                MockClient((request) async {
                  expect(request.method, 'GET');
                  return jsonResponse([
                    {
                      'id': 'branch-id',
                      'name': 'AICOS Nguyễn Huệ',
                      'status': 'Active',
                    },
                  ]);
                }),
              )
            : null;
        final cash =
            screen.startsWith('cashier') ||
                {'API profile', 'main staff'}.contains(screen)
            ? await dashboard(sessions: 3)
            : null;
        if (cash != null) await cash.controller.load();
        final staff = screen == 'main staff'
            ? MainStaffController(cash!.controller.repository.operations)
            : null;
        final cart = {'cart', 'floating cart'}.contains(screen)
            ? CreateOrderController()
            : null;
        if (cart != null) {
          for (final p in const MockProductRepository().products.take(3)) {
            cart.addItem(
              CartItem(
                id: p.id,
                product: p,
                size: p.sizes.first,
                quantity: 2,
                toppings: const [],
                note: 'Ít sữa, topping để riêng',
              ),
            );
          }
        }
        final bar = screen.startsWith('barista')
            ? await BaristaApi().operations()
            : null;
        final product = screen == 'API customization'
            ? await apiProduct(expandedToppings: true)
            : null;
        final takeawayQr = screen == 'takeaway QR'
            ? await (QrApi()..state = 'Pending').repo()
            : null;
        final sessionQr = screen == 'session QR'
            ? await (SessionBillApi()..current = qrBill()).billRepository()
            : null;
        final Widget page = switch (screen) {
          'login' => LoginScreen(
            authentication: const DemoAuthenticationRepository(),
            mainIdentity: MainBackendConfig.enabled ? loginIdentity : null,
          ),
          'API login' => LoginScreen(mainIdentity: loginIdentity!),
          'home' => HomeScreen(
            operations: DemoStaffOperationsRepository.instance,
          ),
          'tables' => TableScreen(
            tableRepository: DemoTableRepository.instance,
            operations: DemoStaffOperationsRepository.instance,
          ),
          'orders' => const OrdersScreen(),
          'notifications' => const NotificationsScreen(),
          'profile' => const ProfileScreen(),
          'create order' => const CreateOrderScreen(tableCode: 'S02'),
          'takeaway create' => const CreateOrderScreen.takeaway(),
          'table detail' => TableDetailScreen(
            tableCode: 'S02',
            repository: source,
          ),
          'session bill' => SessionBillDetailScreen(
            repository: source,
            canManageBill: true,
            amountsBuilder: (_) => amounts,
            staffName: 'Nguyễn Văn An',
            branchName: 'AICOS Nguyễn Huệ',
          ),
          'cashier home' => Scaffold(
            body: CashierHomeDashboard(
              controller: cash!.controller,
              user: cash.controller.repository.operations.identity.user!,
              branch: 'AICOS Nguyễn Huệ',
              onShift: () {},
              onTables: () {},
              onTakeaway: () {},
              onOverview: () {},
              onBills: () {},
              onBill: (_) {},
              onNotifications: () {},
              onProfile: () {},
            ),
          ),
          'cashier overview' => CashierOverviewScreen(
            controller: cash!.controller,
            branch: 'AICOS Nguyễn Huệ',
          ),
          'cashier shift' => MainCashierShiftScreen(
            repository: cash!.controller.repository.shifts,
            branchName: 'AICOS Nguyễn Huệ',
          ),
          'barista' => MainBaristaScreen(operations: bar!),
          'barista ticket' => BaristaTicketScreen(
            operations: bar!,
            ticketId: 'ticket-1',
          ),
          'API table map' => Scaffold(
            body: SafeArea(
              child: MainTableMapView(
                areas: [area('a', 'Tầng trệt'), area('b', 'Phòng riêng')],
                sessions: const [],
                branchName: 'AICOS Nguyễn Huệ',
                onTable: (_) {},
                onTakeaway: () {},
                onCreateTakeaway: () {},
              ),
            ),
          ),
          'receipt' => CustomerReceiptPreview(
            loadReceipt: () async => paidReceipt(),
          ),
          'customization' || 'API customization' => Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ProductCustomizationSheet(
                      product:
                          product ??
                          const MockProductRepository().products.first,
                      allowedToppings: const MockProductRepository().toppings,
                      onSave: (_) {},
                    ),
                  ),
                  child: const Text('Tùy chọn món'),
                ),
              ),
            ),
          ),
          'takeaway QR' => TakeawayQrPaymentScreen(repository: takeawayQr!),
          'session QR' => SessionQrPaymentScreen(repository: sessionQr!),
          'cart' => Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CartBottomSheet(
                      table: billTable(),
                      controller: cart!,
                      onEdit: (_) {},
                      onConfirm: () {},
                    ),
                  ),
                  child: const Text('Mở giỏ'),
                ),
              ),
            ),
          ),
          'floating cart' => Scaffold(
            bottomNavigationBar: FloatingCartBar(
              quantity: cart!.totalQuantity,
              total: cart.totalPrice,
              onTap: () {},
            ),
          ),
          'API order detail' => Scaffold(
            body: MainOrderDetailView(
              order: MainOrder.fromJson(mainOrder()),
              payments: const [],
              busy: false,
              error: null,
              onDeliver: () {},
              onRefresh: () async {},
            ),
          ),
          'API profile' => MainBackendAccountScreen(
            identity: cash!.controller.repository.operations.identity,
          ),
          'main staff' => MainStaffScreen(controller: staff!),
          _ => BillPaymentScreen(
            amount: 165000,
            title: 'Bàn S02',
            reference: 'Phiên S-20261122-0147',
            precheck: () async => true,
          ),
        };
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(viewport.scale),
                padding: const EdgeInsets.only(top: 24, bottom: 24),
              ),
              child: child!,
            ),
            home: page,
          ),
        );
        await tester.pumpAndSettle();
        if (screen.contains('customization')) {
          await tester.tap(find.text('Tùy chọn món'));
          await tester.pumpAndSettle();
        }
        if (screen == 'cart') {
          await tester.tap(find.text('Mở giỏ'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        // Exercise lazily built list content as well as the initial viewport.
        final scrolls = find
            .byWidgetPredicate(
              (w) =>
                  w is Scrollable &&
                  w.axisDirection == AxisDirection.down &&
                  w.physics is! NeverScrollableScrollPhysics,
            )
            .hitTestable();
        if (scrolls.evaluate().isNotEmpty) {
          final scrolling = scrolls
              .evaluate()
              .where(
                (e) =>
                    (e as StatefulElement).state is ScrollableState &&
                    ((e).state as ScrollableState).position.maxScrollExtent > 0,
              )
              .lastOrNull;
          if (scrolling != null) {
            final target = find.byElementPredicate((e) => e == scrolling);
            for (var i = 0; i < 4; i++) {
              await tester.drag(target, Offset(0, -viewport.size.height * .7));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
            (tester.state<ScrollableState>(target)).position.jumpTo(
              tester.state<ScrollableState>(target).position.maxScrollExtent,
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
        if (screen == 'cart') {
          final confirm = find.widgetWithText(FilledButton, 'Xác nhận đơn');
          await tester.ensureVisible(confirm);
          expect(confirm.hitTestable(), findsOneWidget);
          expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
        }
        if (screen.contains('customization')) {
          final save = find.widgetWithText(FilledButton, 'Thêm vào giỏ');
          await tester.ensureVisible(save);
          expect(save.hitTestable(), findsOneWidget);
          expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
        }
        if ([
          'login',
          'API login',
          'create order',
          'takeaway create',
          'cash payment',
          'customization',
          'API customization',
        ].contains(screen)) {
          final fields = find.byType(TextField);
          if (fields.evaluate().isNotEmpty) {
            await tester.ensureVisible(fields.last);
            await tester.showKeyboard(fields.last);
            tester.view.viewInsets = FakeViewPadding(
              bottom: viewport.size.height < 450 ? 140 : 280,
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            tester.view.resetViewInsets();
            await tester.pumpAndSettle();
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
        if (screen != 'table detail') source.dispose();
        cash?.controller.dispose();
        staff?.dispose();
        cart?.dispose();
        takeawayQr?.dispose();
        sessionQr?.dispose();
        DemoSessionRepository.instance.clear();
      });
    }
  }
}
