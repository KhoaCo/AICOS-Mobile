import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_workbench.dart';
import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_test_helpers.dart';

Future<void> _pickTable(WidgetTester tester, String code) async {
  await tester.tap(find.byKey(Key('pos-table-$code')));
  await tester.pump();
}

Future<void> _addProduct(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(Key('pos-product-$id')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Thêm vào giỏ'));
  await tester.pumpAndSettle();
}

Future<void> _send(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('pos-send-order')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Gửi đơn'));
  // The Demo order repository answers after a short delay.
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a cashier picks a table, adds a drink and sends it to the Bar', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = DemoKitchen();
    final benches = <DesktopWorkbench>[];
    await pumpDesktop(
      tester,
      account: 'NV1024',
      kitchen: kitchen,
      workbenches: benches,
    );
    expect(find.text('Chưa chọn bàn'), findsOneWidget);
    // Nothing can be sent before a table and a drink are chosen.
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('pos-send-order')))
          .onPressed,
      isNull,
    );

    await _pickTable(tester, 'S01');
    expect(find.text('Bàn S01'), findsOneWidget);
    await _addProduct(tester, 'p1');
    expect(find.text('Phin Sữa Đá Đậm Vị'), findsWidgets);
    expect(find.byKey(const Key('pos-cart-total')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('pos-cart-total'))).data,
      isNot('0đ'),
    );

    await _send(tester);
    expect(find.textContaining('đến Bar cho bàn S01'), findsOneWidget);
    expect(benches.single.pos!.menu.cart, isEmpty);
    final table = DemoTableRepository.instance.findByCode('S01')!;
    expect(table.orders, hasLength(1));
    expect(table.unpaidAmount, greaterThan(0));
    // The Barista side now has the order as a new ticket.
    final tickets = await kitchen.fetch();
    expect(
      tickets.where(
        (t) =>
            t.table == 'S01' &&
            t.items.first['productName'] == 'Phin Sữa Đá Đậm Vị',
      ),
      hasLength(1),
    );
  });

  testWidgets('declining the confirmation sends nothing', (tester) async {
    setWindow(tester, const Size(1366, 768));
    final benches = <DesktopWorkbench>[];
    await pumpDesktop(tester, account: 'NV1024', workbenches: benches);
    await _pickTable(tester, 'S01');
    await _addProduct(tester, 'p1');
    await tester.tap(find.byKey(const Key('pos-send-order')));
    await tester.pumpAndSettle();
    expect(find.text('Gửi đơn đến Bar?'), findsOneWidget);
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(DemoTableRepository.instance.findByCode('S01')!.orders, isEmpty);
    expect(benches.single.pos!.menu.cart, isNotEmpty);
  });

  testWidgets('sending twice while one send runs creates one order', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final benches = <DesktopWorkbench>[];
    await pumpDesktop(tester, account: 'NV1024', workbenches: benches);
    await _pickTable(tester, 'S01');
    await _addProduct(tester, 'p1');
    await tester.tap(find.byKey(const Key('pos-send-order')));
    await tester.pumpAndSettle();
    final confirm = find.text('Gửi đơn');
    await tester.tap(confirm);
    // The second submit arrives while the first is still waiting for the answer.
    final second = benches.single.pos!.submit();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(await second, isFalse);
    expect(
      DemoTableRepository.instance.findByCode('S01')!.orders,
      hasLength(1),
    );
  });

  testWidgets('a table waiting to be cleaned cannot take an order', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    await pumpDesktop(tester, account: 'NV1024');
    await _pickTable(tester, 'S04');
    await tester.tap(find.byKey(const Key('pos-product-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm vào giỏ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('chờ dọn'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('pos-send-order')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('cash payment asks first, then marks the table paid once', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    await pumpDesktop(tester, account: 'NV1024');
    await _pickTable(tester, 'S01');
    await _addProduct(tester, 'p1');
    await _send(tester);

    await tester.tap(find.byKey(const Key('pos-pay-cash')));
    await tester.pumpAndSettle();
    expect(find.text('Xác nhận thu tiền mặt?'), findsOneWidget);
    // Escape is "no": nothing was paid.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(
      DemoTableRepository.instance.findByCode('S01')!.unpaidAmount,
      greaterThan(0),
    );

    await tester.tap(find.byKey(const Key('pos-pay-cash')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã nhận tiền'));
    await tester.pumpAndSettle();
    expect(DemoTableRepository.instance.findByCode('S01')!.unpaidAmount, 0);
    expect(
      find.textContaining('Đã ghi nhận thu tiền mặt (Demo)'),
      findsOneWidget,
    );
    // Nothing left to collect: the button is off.
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('pos-pay-cash')))
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'search and category filter the menu, and the search survives a resize',
    (tester) async {
      setWindow(tester, const Size(1366, 768));
      await pumpDesktop(tester, account: 'NV1024');
      await tester.enterText(find.byKey(const Key('pos-search')), 'bac xiu');
      await tester.pump();
      expect(find.byKey(const Key('pos-product-p2')), findsOneWidget);
      expect(find.byKey(const Key('pos-product-p1')), findsNothing);

      tester.view.physicalSize = const Size(1024, 768);
      await tester.pump();
      expect(find.byKey(const Key('pos-product-p2')), findsOneWidget);
      expect(find.byKey(const Key('pos-product-p1')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('pos-search')))
            .controller!
            .text,
        'bac xiu',
      );
    },
  );

  testWidgets('table, cart and total survive wide, medium and narrow windows', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final benches = <DesktopWorkbench>[];
    await pumpDesktop(tester, account: 'NV1024', workbenches: benches);
    await _pickTable(tester, 'S01');
    await _addProduct(tester, 'p1');
    final total = tester
        .widget<Text>(find.byKey(const Key('pos-cart-total')))
        .data;

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    expect(find.text('Bàn S01'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('pos-cart-total'))).data,
      total,
    );

    tester.view.physicalSize = const Size(640, 480);
    await tester.pump();
    await tester.tap(find.byKey(const Key('pos-tab-cart')));
    await tester.pump();
    expect(find.text('Bàn S01'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('pos-cart-total'))).data,
      total,
    );
    expect(find.text('Phin Sữa Đá Đậm Vị'), findsOneWidget);

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('pos-cart-total'))).data,
      total,
    );
    expect(benches.single.pos!.menu.cart, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow window moves on to the menu after a table is picked', (
    tester,
  ) async {
    setWindow(tester, const Size(640, 480));
    await pumpDesktop(tester, account: 'NV1024');
    expect(find.byKey(const Key('pos-table-S01')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pos-table-S01')));
    await tester.pump();
    expect(find.byKey(const Key('pos-search')), findsOneWidget);
  });

  testWidgets(
    'signing out asks first and the next user starts with an empty cart',
    (tester) async {
      setWindow(tester, const Size(1366, 768));
      final session = await pumpDesktop(tester, account: 'NV1024');
      await _pickTable(tester, 'S01');
      await _addProduct(tester, 'p1');

      await tester.tap(find.byKey(const Key('desktop-logout')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Giỏ hàng chưa gửi sẽ bị bỏ'), findsOneWidget);
      await tester.tap(find.text('Ở lại'));
      await tester.pumpAndSettle();
      expect(session.signedIn, isTrue);

      await tester.tap(find.byKey(const Key('desktop-logout')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đăng xuất').last);
      await tester.pumpAndSettle();
      expect(session.signedIn, isFalse);
      expect(find.byKey(const Key('login-submit')), findsOneWidget);

      await session.signIn(
        account: 'NV1024',
        password: '123456',
        branchId: 'demo-q1',
      );
      await tester.pumpAndSettle();
      expect(find.text('Chưa chọn bàn'), findsOneWidget);
      expect(find.text('Giỏ trống. Chọn món ở Menu.'), findsNothing);
    },
  );

  testWidgets('the full sign-in works through the form', (tester) async {
    setWindow(tester, const Size(1366, 768));
    final session = DesktopSession(const DemoDesktopAuth());
    addTearDown(session.dispose);
    await tester.pumpWidget(DesktopApp(session: session));
    await tester.pump();
    await tester.pump();

    // Credentials first — no branch field on step 1.
    expect(find.byKey(const Key('login-branch')), findsNothing);
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    expect(find.text('Nhập tài khoản.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('login-account')), 'nv1024');
    await tester.enterText(find.byKey(const Key('login-password')), 'sai');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Sai tài khoản hoặc mật khẩu.'), findsOneWidget);
    expect(find.byKey(const Key('desktop-branch')), findsNothing);

    await tester.enterText(find.byKey(const Key('login-password')), '123456');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    // Step 2: branch after login.
    expect(find.text('Chọn chi nhánh làm việc'), findsOneWidget);
    await tester.tap(find.text('AICOS Quận 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('login-enter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('desktop-branch')), findsOneWidget);
    expect(find.text('AICOS Quận 1'), findsOneWidget);
    expect(find.text('Thu ngân Quận 1'), findsOneWidget);
  });
}
