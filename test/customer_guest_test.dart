import 'package:aicos_mobile/controllers/customer_cart_controller.dart';
import 'package:aicos_mobile/controllers/customer_session_controller.dart';
import 'package:aicos_mobile/models/customer_order.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer_repository.dart';
import 'package:aicos_mobile/repositories/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/mock_product_repository.dart';
import 'package:aicos_mobile/screens/customer/customer_menu_screen.dart';
import 'package:aicos_mobile/screens/customer/customer_shell_screen.dart';
import 'package:aicos_mobile/screens/customer/guest_entry_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CartItem _item(Product product, {int quantity = 1, String sugar = '50%'}) =>
    CartItem(
      id: '',
      product: product,
      size: product.sizes.first,
      quantity: quantity,
      toppings: const [],
      sugar: sugar,
      ice: 'Ít đá',
    );

void main() {
  final products = const MockProductRepository().products;

  group('cart', () {
    test(
      'the same drink with the same options adds up; other options make a new line',
      () {
        final cart = CustomerCartController()
          ..add(_item(products.first))
          ..add(_item(products.first, quantity: 2))
          ..add(_item(products.first, sugar: '0%'));
        expect(cart.items, hasLength(2));
        expect(cart.count, 4);
        expect(cart.subtotal, products.first.price * 4);
      },
    );

    test(
      'changing the cart drops the voucher so its discount is checked again',
      () {
        final cart = CustomerCartController()..add(_item(products.first));
        cart.applyVoucher('giam10', 3500);
        expect(
          (cart.voucherCode, cart.total),
          ('GIAM10', products.first.price - 3500),
        );
        cart.setQuantity(cart.items.single.id, 2);
        expect(cart.voucherCode, isNull);
        expect(cart.discount, 0);
      },
    );
  });

  group('demo rules (mirroring the Backend)', () {
    late DemoCustomerRepository repo;
    setUp(() => repo = DemoCustomerRepository(latency: Duration.zero));

    test(
      'paying a table order earns 1 point per 10.000đ and moves it to the bar',
      () async {
        final table = await repo.scanTable('A01');
        final before = (await repo.loyalty()).points;
        final order = await repo.placeTableOrder(table, [
          _item(products.first, quantity: 3),
        ]);
        expect(order.status, CustomerOrderStatus.pendingPayment);
        final receipt = await repo.pay(
          order,
          CustomerPayMethod.payOs,
          succeed: true,
        );
        expect(receipt.order.status, CustomerOrderStatus.waiting);
        expect(receipt.simulated, isTrue);
        expect((await repo.loyalty()).points, before + order.total ~/ 10000);
      },
    );

    test('a failed payment leaves the order waiting for payment', () async {
      final table = await repo.scanTable('A02');
      final order = await repo.placeTableOrder(table, [_item(products.first)]);
      await expectLater(
        repo.pay(order, CustomerPayMethod.mock, succeed: false),
        throwsA(isA<CustomerException>()),
      );
      expect(
        (await repo.tableOrders(table)).single.status,
        CustomerOrderStatus.pendingPayment,
      );
    });

    test(
      'a paid order is cancelled only with a bank account, and its points are taken back',
      () async {
        final branch = (await repo.branches('demo')).first;
        final slot = (await repo.pickupSlots(
          branch.id,
          DateTime.now().add(const Duration(days: 1)),
        )).firstWhere((s) => s.remaining > 0);
        final order = await repo.placeTakeaway(branch, slot, [
          _item(products.first, quantity: 4),
        ]);
        final paid = (await repo.pay(
          order,
          CustomerPayMethod.mock,
          succeed: true,
        )).order;
        final points = (await repo.loyalty()).points;

        await expectLater(
          repo.cancel(paid, const CancelRequest(reason: 'Đổi ý')),
          throwsA(isA<CustomerException>()),
        );
        final cancelled = await repo.cancel(
          paid,
          const CancelRequest(
            reason: 'Đổi ý',
            bankName: 'Vietcombank',
            bankAccountNumber: '0123456789',
            bankAccountHolder: 'NGUYEN VAN A',
          ),
        );
        expect(cancelled.status, CustomerOrderStatus.cancelled);
        expect(cancelled.refundNote, contains('quản lý chi nhánh'));
        expect((await repo.loyalty()).points, points - paid.total ~/ 10000);
      },
    );

    test('a voucher needs the minimum amount and is used once', () async {
      await expectLater(
        repo.validateVoucher('CHAOBAN20', 30000),
        throwsA(isA<CustomerException>()),
      );
      expect(await repo.validateVoucher('chaoban20', 60000), 20000);
      final table = await repo.scanTable('B05');
      await repo.placeTableOrder(table, [
        _item(products.first, quantity: 2),
      ], voucherCode: 'CHAOBAN20');
      await expectLater(
        repo.validateVoucher('CHAOBAN20', 60000),
        throwsA(isA<CustomerException>()),
      );
    });
  });

  group('screens', () {
    Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

    testWidgets('a guest scans a table, adds a drink, pays and sees the bill', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final session = CustomerSessionController(
        DemoCustomerRepository(latency: Duration.zero),
      )..enterAsGuest();

      await tester.pumpWidget(app(GuestEntryScreen(session: session)));
      await tester.tap(find.byKey(const Key('guest-scan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-A01')));
      await tester.pumpAndSettle();
      expect(find.text('Bàn A01'), findsOneWidget);
      expect(
        find.text('Đăng nhập để tích điểm cho đơn này và dùng voucher.'),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Chọn ${products.first.name}').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cart-bar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cart-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Hoặc gọi nhân viên ra bàn thu tiền'), findsOneWidget);
      await tester.tap(find.text(CustomerPayMethod.payOs.label));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pay-continue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pay-success')));
      await tester.pumpAndSettle();
      expect(find.text('Thanh toán thành công'), findsOneWidget);
      expect(
        find.text('Hóa đơn giả lập của bản demo, chưa gửi lên Backend.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('browsing without a table offers to sign up for takeaway', (
      tester,
    ) async {
      final repo = DemoCustomerRepository(latency: Duration.zero);
      final session = CustomerSessionController(repo)..enterAsGuest();
      final branch = (await repo.branches('demo')).first;
      await tester.pumpWidget(
        app(
          CustomerMenuScreen(
            session: session,
            mode: CustomerMenuMode.browse,
            branch: branch,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('browse-banner-register')), findsOneWidget);
      await tester.tap(find.byTooltip('Chọn ${products.first.name}').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('browse-register')), findsOneWidget);
    });

    testWidgets('a member picks a brand and reaches the member tabs', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final session = CustomerSessionController(
        DemoCustomerRepository(latency: Duration.zero),
      );
      await session.signIn(
        DemoCustomerRepository.demoEmail,
        DemoCustomerRepository.demoPassword,
      );
      await tester.pumpWidget(app(CustomerShellScreen(session: session)));
      await tester.pumpAndSettle();
      expect(find.text('Bạn muốn ghé quán nào?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('brand-demo')));
      await tester.pumpAndSettle();
      expect(find.text('Nhận hàng tại'), findsOneWidget);
      for (final tab in ['Đơn hàng', 'Tích điểm', 'Thông báo', 'Tài khoản']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
      }
      expect(find.text('Xóa dữ liệu cá nhân'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
