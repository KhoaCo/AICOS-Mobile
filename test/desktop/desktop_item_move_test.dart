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

/// Two served rounds of two cups each (four cups) and one round the bar has not handed over.
CashierApi _served() => CashierApi()
  ..addDineIn(id: 'di-1', code: 'ORD-1', delivered: true, status: 'Ready')
  ..addDineIn(id: 'di-2', code: 'ORD-2', delivered: true, status: 'Ready');

Future<void> _open(WidgetTester tester) async {
  await _tap(tester, 'cashier-table-actions');
  await _tap(tester, 'cashier-move-items');
  expect(find.byKey(const Key('items-dialog')), findsOneWidget);
}

bool _confirmEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.byKey(const Key('items-confirm')))
        .onPressed !=
    null;

void main() {
  testWidgets('lists only the served cups and asks for how many leave', (
    tester,
  ) async {
    final api = _served()..addDineIn(id: 'di-3', code: 'ORD-3');
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('items-row-di-1-i1')), findsOneWidget);
    expect(find.byKey(const Key('items-row-di-2-i1')), findsOneWidget);
    // The round that is not handed over yet cannot be split.
    expect(find.byKey(const Key('items-row-di-3-i1')), findsNothing);
    expect(_confirmEnabled(tester), isFalse);
    await _tap(tester, 'items-plus-di-1-i1');
    expect(find.text('1'), findsWidgets);
    await _tap(tester, 'items-plus-di-1-i1');
    await _tap(tester, 'items-plus-di-1-i1'); // never above what is left
    expect(
      tester.widget<Text>(find.byKey(const Key('items-count-di-1-i1'))).data,
      '2',
    );
    await _tap(tester, 'items-minus-di-1-i1');
    expect(
      tester.widget<Text>(find.byKey(const Key('items-count-di-1-i1'))).data,
      '1',
    );
    expect(api.itemPosts, isEmpty);
  });

  testWidgets('taking every cup of the table is not allowed', (tester) async {
    final api = _served();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    for (final id in ['di-1-i1', 'di-2-i1']) {
      await _tap(tester, 'items-plus-$id');
      await _tap(tester, 'items-plus-$id');
    }
    await _tap(tester, 'items-free-S03');
    expect(find.byKey(const Key('items-leave-one')), findsOneWidget);
    expect(_confirmEnabled(tester), isFalse);
  });

  testWidgets('moves one cup to a table with guests', (tester) async {
    final api = _served();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'items-plus-di-1-i1');
    await _tap(tester, 'items-target-S02');
    expect(find.byKey(const Key('items-summary')), findsOneWidget);
    await _tap(tester, 'items-confirm');

    expect(api.itemPosts, hasLength(1));
    final post = api.itemPosts.single;
    expect(post.session, 's1');
    expect(post.body, {
      'lines': [
        {'itemId': 'di-1-i1', 'quantity': 1},
      ],
      'expectedSourceTableId': 't1',
      'targetSessionId': 's2',
      'expectedTargetTableId': 't2',
    });
    expect(find.byKey(const Key('items-dialog')), findsNothing);
    expect(find.text('Đã tách 1 ly sang bàn S02, bill riêng.'), findsOneWidget);
  });

  testWidgets('moves cups to a free table, which opens a session', (
    tester,
  ) async {
    final api = _served();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'items-plus-di-2-i1');
    await _tap(tester, 'items-free-S03');
    await _tap(tester, 'items-confirm');
    expect(api.itemPosts.single.body['targetQrToken'], 'token-S03');
    expect(api.itemPosts.single.body.containsKey('targetSessionId'), isFalse);
    expect(
      find.textContaining('Đã tách 1 ly sang bàn S03 (đã mở phiên mới)'),
      findsOneWidget,
    );
  });

  testWidgets('says plainly when the new tickets are still being made', (
    tester,
  ) async {
    final api = _served()..itemsSyncPending = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'items-plus-di-1-i1');
    await _tap(tester, 'items-target-S02');
    await _tap(tester, 'items-confirm');
    expect(find.textContaining('không ai phải bấm nhận'), findsOneWidget);
  });

  testWidgets('a refusal says why, and the next try is a new request', (
    tester,
  ) async {
    final api = _served()
      ..refuseNextItemsWith = 409
      ..itemsRefusalCode = 'split.order_discount';
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'items-plus-di-1-i1');
    await _tap(tester, 'items-target-S02');
    await _tap(tester, 'items-confirm');
    expect(find.byKey(const Key('items-dialog')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('items-problem')),
        matching: find.textContaining('đang có giảm giá'),
      ),
      findsOneWidget,
    );
    await _tap(tester, 'items-confirm');
    expect(api.itemPosts, hasLength(2));
    expect(api.itemPosts[0].key, isNot(api.itemPosts[1].key));
    expect(find.byKey(const Key('items-dialog')), findsNothing);
  });

  testWidgets('a lost answer is retried with the same key and splits once', (
    tester,
  ) async {
    final api = _served()..dropNextItemsAnswer = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'items-plus-di-1-i1');
    await _tap(tester, 'items-target-S02');
    await _tap(tester, 'items-confirm');
    expect(find.byKey(const Key('items-dialog')), findsOneWidget);
    expect(find.textContaining('Chưa biết kết quả'), findsOneWidget);

    await _tap(tester, 'items-confirm');
    expect(api.itemPosts, hasLength(2));
    expect(api.itemPosts[0].key, api.itemPosts[1].key);
    expect(find.byKey(const Key('items-dialog')), findsNothing);
  });

  testWidgets('says so when the hệ thống has it off', (tester) async {
    final api = _served()..itemsEnabled = false;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'items-plus-di-1-i1');
    await _tap(tester, 'items-target-S02');
    await _tap(tester, 'items-confirm');
    expect(find.textContaining('chưa có hoặc chưa bật tách món'), findsOneWidget);
  });

  testWidgets('a table with nothing served says so', (tester) async {
    await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('items-none')), findsOneWidget);
    expect(_confirmEnabled(tester), isFalse);
  });
}
