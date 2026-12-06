import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aicos_mobile/widgets/desktop/pos_cart_panel.dart'
    show PosCartLine;

import 'cashier_api_fake.dart';

Future<void> openTables(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
}

/// Table S03 has no session (a new one would be opened); S01 has one (the order is added to it).
Future<void> startOrderAt(WidgetTester tester, String table) async {
  await openTables(tester);
  await tapTable(tester, Key('cashier-table-$table'));
  await settle(tester);
  await tester.tap(find.byKey(const Key('cashier-start-order')));
  await settle(tester);
}

Future<void> addProduct(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(Key('pos-product-$id')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Thêm vào giỏ'));
  await tester.pumpAndSettle();
}

Future<void> send(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('order-send')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Gửi đơn'));
  await settle(tester);
}

void main() {
  testWidgets(
    'a new table: pick a drink and the order is saved once, with a key',
    (tester) async {
      final (api, _) = await pumpCashier(tester);
      await startOrderAt(tester, 'S03');
      expect(find.textContaining('Bàn S03 · Phiên'), findsOneWidget);
      expect(find.text('Mở phiên mới cho bàn này.'), findsOneWidget);
      // The branch menu comes from the Backend, with its own categories.
      expect(find.byKey(const Key('pos-product-prod-1')), findsOneWidget);
      expect(find.byKey(const Key('pos-category-cat-tea')), findsOneWidget);
      expect(api.orderPosts, isEmpty);

      await addProduct(tester, 'prod-1');
      expect(find.text('Phin Sữa Đá'), findsWidgets);
      await send(tester);

      expect(api.orderPosts, hasLength(1));
      final post = api.orderPosts.single;
      expect(post.key, isNotEmpty);
      expect(post.body['type'], 'DineIn');
      expect(post.body['tableId'], 't3');
      expect(post.body['tableNumber'], 'S03');
      // A table without a session sends no expected session.
      expect(post.body.containsKey('expectedSessionId'), isFalse);
      expect((post.body['items'] as List).single['productId'], 'prod-1');
      expect(
        find.textContaining('Backend đã lưu đơn ORD-NEW1'),
        findsOneWidget,
      );
      expect(find.text('Giỏ trống. Chọn món ở Menu.'), findsOneWidget);
      // The tables were read again after the order.
      expect(
        api.reads.where((r) => r.contains('/qr/sessions')).length,
        greaterThan(1),
      );
    },
  );

  testWidgets('adding to an open session carries that session id', (
    tester,
  ) async {
    final (api, _) = await pumpCashier(tester);
    await startOrderAt(tester, 'S01');
    expect(find.text('Gọi thêm vào phiên đang mở của bàn.'), findsOneWidget);
    await addProduct(tester, 'prod-2');
    await send(tester);
    expect(api.orderPosts.single.body['expectedSessionId'], 's1');
  });

  testWidgets('declining the confirmation sends nothing and keeps the cart', (
    tester,
  ) async {
    final (api, _) = await pumpCashier(tester);
    await startOrderAt(tester, 'S03');
    await addProduct(tester, 'prod-1');
    await tester.tap(find.byKey(const Key('order-send')));
    await tester.pumpAndSettle();
    expect(find.text('Gửi đơn đến Bar?'), findsOneWidget);
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(api.orderPosts, isEmpty);
    expect(find.text('Giỏ trống. Chọn món ở Menu.'), findsNothing);
  });

  testWidgets('nothing can be sent without a table or without a drink', (
    tester,
  ) async {
    await pumpCashier(tester);
    await tester.ensureVisible(find.byKey(const Key('cashier-tab-order')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cashier-tab-order')));
    await settle(tester);
    expect(find.byKey(const Key('order-subtitle')), findsOneWidget);
    expect(find.text('Chưa chọn bàn'), findsWidgets);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('order-send')))
          .onPressed,
      isNull,
    );
    // A tile of the menu is off while there is no table to order for.
    await tester.tap(
      find.byKey(const Key('pos-product-prod-1')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Thêm vào giỏ'), findsNothing);
  });

  testWidgets(
    'a lost answer locks the cart; resending carries the same key and lines and saves one order',
    (tester) async {
      final api = CashierApi()..loseNextOrderAnswer = true;
      await pumpCashier(tester, api: api);
      await startOrderAt(tester, 'S03');
      await addProduct(tester, 'prod-1');
      await send(tester);

      expect(find.byKey(const Key('order-uncertain')), findsOneWidget);
      expect(api.orders, hasLength(1)); // the Backend did save it
      // Everything is locked: no more sending, no changing the cart, no menu.
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('order-send')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(
              find
                  .descendant(
                    of: find.byType(PosCartLine),
                    matching: find.widgetWithIcon(IconButton, Icons.add),
                  )
                  .first,
            )
            .onPressed,
        isNull,
      );

      await tester.ensureVisible(find.byKey(const Key('order-retry')));

      await tester.pump();

      await tester.tap(find.byKey(const Key('order-retry')));
      await settle(tester);
      expect(api.orderPosts, hasLength(2));
      expect(api.orderPosts[1].key, api.orderPosts[0].key);
      expect(api.orderPosts[1].body, api.orderPosts[0].body);
      expect(api.orders, hasLength(1)); // still one order
      expect(find.byKey(const Key('order-uncertain')), findsNothing);
      expect(
        find.textContaining('Backend đã lưu đơn ORD-NEW1'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'releasing the lock needs a confirmation, and then a new key is used',
    (tester) async {
      final api = CashierApi()..loseNextOrderAnswer = true;
      await pumpCashier(tester, api: api);
      await startOrderAt(tester, 'S03');
      await addProduct(tester, 'prod-1');
      await send(tester);

      await tester.ensureVisible(find.byKey(const Key('order-release')));

      await tester.pump();

      await tester.tap(find.byKey(const Key('order-release')));
      await tester.pumpAndSettle();
      expect(find.text('Bỏ khóa giỏ hàng?'), findsOneWidget);
      // Backing out leaves the lock in place.
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('order-uncertain')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('order-release')));

      await tester.pump();

      await tester.tap(find.byKey(const Key('order-release')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đã kiểm tra, bỏ khóa'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('order-uncertain')), findsNothing);
      await send(tester);
      expect(api.orderPosts, hasLength(2));
      expect(api.orderPosts[1].key, isNot(api.orderPosts[0].key));
    },
  );

  testWidgets('"check the table" opens that table so the bill can be read', (
    tester,
  ) async {
    final api = CashierApi()..loseNextOrderAnswer = true;
    await pumpCashier(tester, api: api);
    await startOrderAt(tester, 'S01');
    await addProduct(tester, 'prod-1');
    await send(tester);
    await tester.ensureVisible(find.byKey(const Key('order-check-table')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('order-check-table')));
    await settle(tester);
    expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);
    expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);
    // The order stays locked while the cashier looks.
    await tester.ensureVisible(find.byKey(const Key('cashier-tab-order')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cashier-tab-order')));
    await settle(tester);
    expect(find.byKey(const Key('order-uncertain')), findsOneWidget);
  });

  testWidgets(
    'a refusal (409) keeps the cart and explains; nothing stays pending',
    (tester) async {
      final api = CashierApi()..refuseNextOrderWith = 409;
      await pumpCashier(tester, api: api);
      await startOrderAt(tester, 'S01');
      await addProduct(tester, 'prod-1');
      await send(tester);
      expect(find.textContaining('đã thay đổi'), findsOneWidget);
      expect(find.byKey(const Key('order-uncertain')), findsNothing);
      expect(api.orders, isEmpty);
      // The cart is still there and can be sent again.
      expect(find.text('Giỏ trống. Chọn món ở Menu.'), findsNothing);
      await send(tester);
      expect(api.orders, hasLength(1));
    },
  );

  testWidgets('a bill the Backend holds says so instead of "table changed"', (
    tester,
  ) async {
    final api = CashierApi()
      ..refuseNextOrderWith = 409
      ..refuseOrderCode = 'billing.session_frozen';
    await pumpCashier(tester, api: api);
    await startOrderAt(tester, 'S01');
    await addProduct(tester, 'prod-1');
    await send(tester);
    expect(find.textContaining('Phiên đang thu tiền'), findsOneWidget);
    expect(find.textContaining('đã thay đổi'), findsNothing);
  });

  testWidgets('an unreachable menu shows the error with retry', (tester) async {
    final api = CashierApi()..menuFails = true;
    await pumpCashier(tester, api: api);
    await startOrderAt(tester, 'S03');
    expect(find.text('Chưa tải được menu'), findsOneWidget);
    api.menuFails = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.byKey(const Key('pos-product-prod-1')), findsOneWidget);
  });

  testWidgets('a cart for one table is not moved to another without asking', (
    tester,
  ) async {
    final (api, _) = await pumpCashier(tester);
    await startOrderAt(tester, 'S03');
    await addProduct(tester, 'prod-1');
    await openTables(tester);
    await tapTable(tester, const Key('cashier-table-S01'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('cashier-start-order')));
    await tester.pumpAndSettle();
    expect(find.text('Đổi bàn gọi món?'), findsOneWidget);
    await tester.tap(find.text('Giữ giỏ'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('cashier-tab-order')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cashier-tab-order')));
    await settle(tester);
    expect(find.textContaining('Bàn S03 · Phiên'), findsOneWidget);
    expect(api.orderPosts, isEmpty);
  });

  testWidgets('table, cart and total survive wide, medium and narrow windows', (
    tester,
  ) async {
    await pumpCashier(tester);
    await startOrderAt(tester, 'S03');
    await addProduct(tester, 'prod-1');
    final total = tester
        .widget<Text>(find.byKey(const Key('order-total')))
        .data;

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    expect(find.textContaining('Bàn S03 · Phiên'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('order-total'))).data,
      total,
    );

    tester.view.physicalSize = const Size(640, 480);
    await tester.pump();
    // Narrow: the menu first; the cart is one tab away and keeps its lines.
    await tester.tap(find.byKey(const Key('order-tab-cart')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('order-total'))).data,
      total,
    );
    // The header has four tabs now and wraps in a narrow window, so the cart list may need a scroll before its first line is built.
    for (
      var i = 0;
      i < 10 && find.text('Phin Sữa Đá').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -60));
      await tester.pump();
    }
    expect(find.text('Phin Sữa Đá'), findsOneWidget);

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('order-total'))).data,
      total,
    );
    expect(tester.takeException(), isNull);
  });

  for (final entry in {
    '640x480': const Size(640, 480),
    '1024x768': const Size(1024, 768),
    '1366x768': const Size(1366, 768),
  }.entries) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('ordering fits at ${entry.key} @${scale}x', (tester) async {
        final (_, _) = await pumpCashierAt(tester, entry.value, scale);
        await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('cashier-tab-tables')));
        await settle(tester);
        await tapTable(tester, const Key('cashier-table-S03'));
        await settle(tester);
        // The buttons follow the content in a short window: scroll to them first.
        await tester.ensureVisible(
          find.byKey(const Key('cashier-start-order')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('cashier-start-order')));
        await settle(tester);
        expect(tester.takeException(), isNull);
        if (find.byKey(const Key('order-tab-cart')).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const Key('order-tab-cart')));
          await tester.pump();
        }
        expect(tester.takeException(), isNull);
        final send = find.byKey(const Key('order-send'));
        expect(send, findsOneWidget);
        expect(
          tester.getRect(send).bottom <= entry.value.height + 0.5,
          isTrue,
          reason: 'the send button is below the window',
        );
      });
    }
  }

  testWidgets(
    'a sign-in ended by the Backend while sending returns to sign-in',
    (tester) async {
      final api = CashierApi()..refuseNextOrderWith = 401;
      final (_, session) = await pumpCashier(tester, api: api);
      await startOrderAt(tester, 'S03');
      await addProduct(tester, 'prod-1');
      await send(tester);
      expect(session.signedIn, isFalse);
      expect(find.byKey(const Key('login-submit')), findsOneWidget);
    },
  );
}
