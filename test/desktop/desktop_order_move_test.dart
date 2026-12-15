import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_order_main_test.dart' show openTables;

Future<void> _openTable(WidgetTester tester, String code) async {
  await openTables(tester);
  await tapTable(tester, Key('cashier-table-$code'));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

CashierApi _twoOrders() => CashierApi()
  ..addDineIn(id: 'di-1', code: 'ORD-1', amount: 50000)
  ..addDineIn(id: 'di-2', code: 'ORD-2', amount: 40000);

Future<void> _open(WidgetTester tester) async {
  await _tap(tester, 'cashier-table-actions');
  await _tap(tester, 'cashier-move-orders');
  expect(find.byKey(const Key('move-dialog')), findsOneWidget);
}

bool _confirmEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.byKey(const Key('move-confirm')))
        .onPressed !=
    null;

void main() {
  testWidgets('one order only: the entry is off and says why', (tester) async {
    await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
    await _openTable(tester, 'S01');
    await _tap(tester, 'cashier-table-actions');
    final item = tester.widget<MenuItemButton>(
      find.descendant(
        of: find.byKey(const Key('cashier-move-orders')),
        matching: find.byType(MenuItemButton),
      ),
    );
    expect(item.onPressed, isNull);
    expect(find.textContaining('Cần ít nhất hai đơn'), findsOneWidget);
  });

  testWidgets('lists the orders, the tables with guests and the free tables', (
    tester,
  ) async {
    final api = _twoOrders();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('move-order-ORD-1')), findsOneWidget);
    expect(find.byKey(const Key('move-order-ORD-2')), findsOneWidget);
    expect(find.byKey(const Key('move-target-S02')), findsOneWidget);
    expect(find.byKey(const Key('move-free-S03')), findsOneWidget);
    expect(_confirmEnabled(tester), isFalse);
    // Ticking every order is not allowed: one must stay.
    await _tap(tester, 'move-order-ORD-1');
    await _tap(tester, 'move-order-ORD-2');
    await _tap(tester, 'move-free-S03');
    expect(find.byKey(const Key('move-leave-one')), findsOneWidget);
    expect(_confirmEnabled(tester), isFalse);
    expect(api.movePosts, isEmpty);
  });

  testWidgets('moves one order to a table with guests', (tester) async {
    final api = _twoOrders();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'move-order-ORD-2');
    await _tap(tester, 'move-target-S02');
    expect(find.byKey(const Key('move-summary')), findsOneWidget);
    await _tap(tester, 'move-confirm');

    expect(api.movePosts, hasLength(1));
    final post = api.movePosts.single;
    expect(post.session, 's1');
    expect(post.body, {
      'orderIds': ['di-2'],
      'expectedSourceTableId': 't1',
      'targetSessionId': 's2',
      'expectedTargetTableId': 't2',
    });
    expect(find.byKey(const Key('move-dialog')), findsNothing);
    expect(
      find.text('Đã chuyển 1 đơn sang bàn S02, bill riêng.'),
      findsOneWidget,
    );
  });

  testWidgets('moves an order to a free table, which opens a session', (
    tester,
  ) async {
    final api = _twoOrders();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'move-order-ORD-1');
    await _tap(tester, 'move-free-S03');
    await _tap(tester, 'move-confirm');
    expect(api.movePosts.single.body['targetQrToken'], 'token-S03');
    expect(api.movePosts.single.body.containsKey('targetSessionId'), isFalse);
    expect(
      find.text('Đã chuyển 1 đơn sang bàn S03 (đã mở phiên mới), bill riêng.'),
      findsOneWidget,
    );
  });

  testWidgets('a saved move the Bar has not heard of is said plainly', (
    tester,
  ) async {
    final api = _twoOrders()..moveSyncPending = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'move-order-ORD-2');
    await _tap(tester, 'move-target-S02');
    await _tap(tester, 'move-confirm');
    expect(find.textContaining('không ai phải bấm nhận'), findsOneWidget);
  });

  testWidgets('a refusal says why, and the next try is a new request', (
    tester,
  ) async {
    final api = _twoOrders()
      ..refuseNextMoveWith = 409
      ..moveRefusalCode = 'billing.session_frozen';
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'move-order-ORD-2');
    await _tap(tester, 'move-target-S02');
    await _tap(tester, 'move-confirm');
    expect(find.byKey(const Key('move-dialog')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('move-problem')),
        matching: find.textContaining('đã chốt thu hoặc đã thanh toán'),
      ),
      findsOneWidget,
    );
    await _tap(tester, 'move-confirm');
    expect(api.movePosts, hasLength(2));
    expect(api.movePosts[0].key, isNot(api.movePosts[1].key));
    expect(find.byKey(const Key('move-dialog')), findsNothing);
  });

  testWidgets('a lost answer is retried with the same key and moves once', (
    tester,
  ) async {
    final api = _twoOrders()..dropNextMoveAnswer = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'move-order-ORD-2');
    await _tap(tester, 'move-target-S02');
    await _tap(tester, 'move-confirm');
    expect(find.byKey(const Key('move-dialog')), findsOneWidget);
    expect(find.textContaining('Chưa biết kết quả'), findsOneWidget);

    await _tap(tester, 'move-confirm');
    expect(api.movePosts, hasLength(2));
    expect(api.movePosts[0].key, api.movePosts[1].key);
    expect(find.byKey(const Key('move-dialog')), findsNothing);
  });

  testWidgets('says so when the hệ thống has it off', (tester) async {
    final api = _twoOrders()..moveEnabled = false;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'move-order-ORD-2');
    await _tap(tester, 'move-target-S02');
    await _tap(tester, 'move-confirm');
    expect(find.textContaining('chưa có hoặc chưa bật chuyển đơn'), findsOneWidget);
  });
}
