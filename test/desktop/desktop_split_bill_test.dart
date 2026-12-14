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

Future<void> _open(WidgetTester tester) async {
  await _tap(tester, 'cashier-table-actions');
  await _tap(tester, 'cashier-split');
  expect(find.byKey(const Key('split-dialog')), findsOneWidget);
}

Future<void> _addGroup(WidgetTester tester) async {
  await _tap(tester, 'split-add-group');
  await _tap(tester, 'split-name-ok');
}

Map<String, dynamic> _group(String id, String name, Map<String, int> items) => {
  'id': id,
  'name': name,
  'items': [
    for (final e in items.entries) {'orderItemId': e.key, 'quantity': e.value},
  ],
};

CashierApi _api() => CashierApi()..addDineIn(code: 'ORD-1');

void main() {
  testWidgets('the button is on a table with a bill only', (tester) async {
    await pumpCashier(tester, api: _api());
    await _openTable(tester, 'S01');
    expect(find.byKey(const Key('cashier-table-actions')), findsOneWidget);
    await tapTable(tester, const Key('cashier-table-S03'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cashier-split')), findsNothing);
  });

  testWidgets('opens on the root bill with no group and nothing to save', (
    tester,
  ) async {
    await pumpCashier(tester, api: _api());
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.text('Tách bill · Bàn S01'), findsOneWidget);
    expect(find.text('Tổng bill gốc: 90.000đ'), findsOneWidget);
    expect(find.byKey(const Key('split-empty')), findsOneWidget);
    expect(find.byKey(const Key('split-note')), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('split-save')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('shares items into a group and saves the whole plan once', (
    tester,
  ) async {
    final api = _api();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _addGroup(tester);
    expect(find.byKey(const Key('split-group-0')), findsOneWidget);
    expect(find.text('Nhóm 1'), findsOneWidget);

    await _tap(tester, 'split-group-0-items');
    await _tap(tester, 'split-plus-item-1');
    await _tap(tester, 'split-plus-item-1');
    expect(find.byKey(const Key('split-count-item-1')), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('split-plus-item-1')))
          .onPressed,
      isNull,
    );
    await _tap(tester, 'split-items-ok');
    expect(find.text('Phin sữa × 2'), findsOneWidget);
    expect(find.text('Dự kiến: 60.000đ'), findsOneWidget);
    expect(find.text('Dự kiến chưa chia: 30.000đ'), findsOneWidget);
    expect(find.byKey(const Key('split-dirty')), findsOneWidget);
    expect(api.splitPuts, isEmpty);

    await _tap(tester, 'split-save');
    expect(api.splitPuts, hasLength(1));
    final put = api.splitPuts.single;
    expect(put.key, isNotEmpty);
    expect(put.body['version'], 0);
    expect(put.body['sessionId'], 's1');
    final groups = put.body['groups'] as List;
    expect(groups, hasLength(1));
    expect((groups.single as Map)['name'], 'Nhóm 1');
    expect((groups.single as Map)['items'], [
      {'orderItemId': 'item-1', 'quantity': 2},
    ]);
    // Saved: the Backend's own numbers are shown, nothing is waiting.
    expect(find.byKey(const Key('split-dirty')), findsNothing);
    expect(find.text('Đã chia: 60.000đ'), findsOneWidget);
    expect(find.text('Chưa chia: 30.000đ'), findsOneWidget);
    expect(find.text('Tạm tính: 60.000đ'), findsOneWidget);
  });

  testWidgets('an item taken by one group is not left for the next', (
    tester,
  ) async {
    final api = _api()
      ..splitGroups = [
        _group('g1', 'Nhóm A', {'item-1': 2}),
      ];
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _addGroup(tester);
    await _tap(tester, 'split-group-1-items');
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('split-plus-item-1')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const Key('split-plus-item-2')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('a group with items cannot be deleted, an empty one can', (
    tester,
  ) async {
    final api = _api()
      ..splitGroups = [
        _group('g1', 'Nhóm A', {'item-2': 1}),
        _group('g2', 'Nhóm B', {}),
      ];
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    Future<void> check(int i, bool canDelete) async {
      final button = tester.widget<TextButton>(
        find.byKey(Key('split-group-$i-delete')),
      );
      expect(button.onPressed != null, canDelete);
    }

    await check(0, false);
    await check(1, true);
    await _tap(tester, 'split-group-1-delete');
    expect(find.byKey(const Key('split-group-1')), findsNothing);
    expect(find.byKey(const Key('split-dirty')), findsOneWidget);
  });

  testWidgets('renames a group', (tester) async {
    await pumpCashier(tester, api: _api());
    await _openTable(tester, 'S01');
    await _open(tester);
    await _addGroup(tester);
    await _tap(tester, 'split-group-0-rename');
    await tester.enterText(find.byKey(const Key('split-name')), 'Anh Nam');
    await tester.pump();
    await _tap(tester, 'split-name-ok');
    expect(find.text('Anh Nam'), findsOneWidget);
  });

  testWidgets('a save without an answer can only be sent again as itself', (
    tester,
  ) async {
    final api = _api()..loseNextSplitAnswer = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _addGroup(tester);
    await _tap(tester, 'split-group-0-items');
    await _tap(tester, 'split-plus-item-2');
    await _tap(tester, 'split-items-ok');
    await _tap(tester, 'split-save');

    expect(find.byKey(const Key('split-problem')), findsOneWidget);
    expect(find.textContaining('Chưa rõ kết quả lưu'), findsOneWidget);
    expect(find.byKey(const Key('split-save')), findsNothing);
    expect(find.byKey(const Key('split-add-group')), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('split-add-group')))
          .onPressed,
      isNull,
    );

    await _tap(tester, 'split-retry');
    expect(api.splitPuts, hasLength(2));
    expect(api.splitPuts.first.key, api.splitPuts.last.key);
    expect(api.splitPuts.first.body, api.splitPuts.last.body);
    expect(find.byKey(const Key('split-problem')), findsNothing);
    expect(find.byKey(const Key('split-retry')), findsNothing);
  });

  testWidgets('a bill that is being paid cannot be shared again', (
    tester,
  ) async {
    final api = _api()
      ..splitGroups = [
        _group('g1', 'Nhóm A', {'item-1': 1}),
      ]
      ..splitEditable = false;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('split-readonly')), findsOneWidget);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('split-add-group')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(const Key('split-group-0-items')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('a plan older than the bill is only for checking, then redone', (
    tester,
  ) async {
    final api = _api()
      ..splitGroups = [
        _group('g1', 'Nhóm A', {'item-1': 1}),
      ]
      ..splitStale = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('split-stale')), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.byKey(const Key('split-group-0-items')))
          .onPressed,
      isNull,
    );
    await _tap(tester, 'split-restart');
    await _tap(tester, 'split-confirm-yes');
    expect(api.splitPuts, hasLength(1));
    expect((api.splitPuts.single.body['groups'] as List).single, {
      'id': 'g1',
      'name': 'Nhóm A',
      'items': <Object>[],
    });
  });

  testWidgets('says so when the hệ thống has not turned it on', (tester) async {
    final api = _api()..splitReadStatus = 503;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('split-problem')), findsOneWidget);
    expect(find.textContaining('chưa bật chia nhóm'), findsOneWidget);
    expect(find.byKey(const Key('split-root-total')), findsNothing);
  });

  testWidgets('closing with changes not saved asks first', (tester) async {
    await pumpCashier(tester, api: _api());
    await _openTable(tester, 'S01');
    await _open(tester);
    await _addGroup(tester);
    await _tap(tester, 'split-close');
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
    await _tap(tester, 'split-confirm-no');
    expect(find.byKey(const Key('split-dialog')), findsOneWidget);
    await _tap(tester, 'split-close');
    await _tap(tester, 'split-confirm-yes');
    expect(find.byKey(const Key('split-dialog')), findsNothing);
  });

  testWidgets('lists the saves with who made them', (tester) async {
    final api = _api();
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'split-history');
    expect(find.byKey(const Key('split-history-empty')), findsOneWidget);
    await _tap(tester, 'split-history-close');
    await _addGroup(tester);
    await _tap(tester, 'split-group-0-items');
    await _tap(tester, 'split-plus-item-2');
    await _tap(tester, 'split-items-ok');
    await _tap(tester, 'split-save');
    await _tap(tester, 'split-history');
    expect(find.text('Cập nhật nhóm / số lượng'), findsOneWidget);
    expect(find.byKey(const Key('split-history-empty')), findsNothing);
  });
}
