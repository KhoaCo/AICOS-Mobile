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
  await _tap(tester, 'cashier-merge');
  expect(find.byKey(const Key('merge-dialog')), findsOneWidget);
}

bool _confirmEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.byKey(const Key('merge-confirm')))
        .onPressed !=
    null;

void main() {
  _historyTests();

  testWidgets('the entry is on a table with a session only', (tester) async {
    await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
    await _openTable(tester, 'S01');
    await _tap(tester, 'cashier-table-actions');
    expect(find.byKey(const Key('cashier-merge')), findsOneWidget);
  });

  testWidgets('offers the other tables with guests and asks the hệ thống', (
    tester,
  ) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..s2Due = 40000;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('merge-note')), findsOneWidget);
    expect(find.byKey(const Key('merge-source-S02')), findsOneWidget);
    expect(find.byKey(const Key('merge-source-S01')), findsNothing);
    expect(find.byKey(const Key('merge-source-S03')), findsNothing);
    expect(_confirmEnabled(tester), isFalse);

    await _tap(tester, 'merge-source-S02');
    expect(api.mergeChecks, ['s1<s2']);
    expect(find.byKey(const Key('merge-summary')), findsOneWidget);
    expect(find.textContaining('S02 (2 đơn · 40.000'), findsOneWidget);
    expect(_confirmEnabled(tester), isTrue);
    expect(api.mergePosts, isEmpty);
    await _tap(tester, 'merge-close');
    expect(api.mergePosts, isEmpty);
    expect(api.writes.where((w) => w.contains('/merge')), isEmpty);
  });

  testWidgets('merges, and the floor shows one bill and a free table', (
    tester,
  ) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..s2Due = 40000;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'merge-source-S02');
    await _tap(tester, 'merge-confirm');

    expect(api.mergePosts, hasLength(1));
    final post = api.mergePosts.single;
    expect(post.session, 's1');
    expect(post.key, isNotEmpty);
    expect(post.body, {
      'sourceSessionId': 's2',
      'expectedSourceTableId': 't2',
      'expectedTargetTableId': 't1',
    });
    expect(find.byKey(const Key('merge-dialog')), findsNothing);
    expect(
      find.text('Đã gộp S02 vào S01: một bill, bàn S02 đã trống.'),
      findsOneWidget,
    );
    // The floor was read again: S02 has no guests now.
    await _tap(tester, 'cashier-table-actions');
    await _tap(tester, 'cashier-merge');
    expect(find.byKey(const Key('merge-source-S02')), findsNothing);
    expect(find.byKey(const Key('merge-no-source')), findsOneWidget);
  });

  testWidgets('a saved merge the Bar has not heard of is said plainly', (
    tester,
  ) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..mergeSyncPending = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'merge-source-S02');
    await _tap(tester, 'merge-confirm');
    expect(find.byKey(const Key('merge-dialog')), findsNothing);
    expect(find.textContaining('không ai phải bấm nhận'), findsOneWidget);
  });

  testWidgets('a refusal says why in words and merges nothing', (tester) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..refuseNextMergeWith = 409;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'merge-source-S02');
    await _tap(tester, 'merge-confirm');
    expect(find.byKey(const Key('merge-dialog')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('merge-problem')),
        matching: find.textContaining('đã chốt thu hoặc đã thanh toán'),
      ),
      findsOneWidget,
    );
    expect(api.s2Merged, isFalse);
    // The check is asked again before another try.
    expect(_confirmEnabled(tester), isFalse);
    await _tap(tester, 'merge-source-S02');
    expect(_confirmEnabled(tester), isTrue);
    await _tap(tester, 'merge-confirm');
    expect(api.s2Merged, isTrue);
    // A refusal means nothing was saved, so the second try is a new request.
    expect(api.mergePosts.map((p) => p.key).toSet(), hasLength(2));
  });

  testWidgets('the check lists every reason and blocks the button', (
    tester,
  ) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..mergeReasons.addAll([
        'billing.session_frozen',
        'merge.source_discount',
      ]);
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'merge-source-S02');
    expect(find.byKey(const Key('merge-reasons')), findsOneWidget);
    expect(
      find.textContaining('đã chốt thu hoặc đã thanh toán'),
      findsOneWidget,
    );
    expect(find.textContaining('Gỡ giảm giá của bàn đó'), findsOneWidget);
    expect(find.byKey(const Key('merge-summary')), findsNothing);
    expect(_confirmEnabled(tester), isFalse);
    expect(api.mergePosts, isEmpty);
  });

  testWidgets('a lost answer is retried with the same key and merges once', (
    tester,
  ) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..dropNextMergeAnswer = true;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'merge-source-S02');
    await _tap(tester, 'merge-confirm');
    expect(find.byKey(const Key('merge-dialog')), findsOneWidget);
    expect(find.textContaining('Chưa biết kết quả'), findsOneWidget);
    expect(api.s2Merged, isTrue); // saved, the answer was lost

    await _tap(tester, 'merge-confirm');
    expect(api.mergePosts, hasLength(2));
    expect(api.mergePosts[0].key, api.mergePosts[1].key);
    expect(find.byKey(const Key('merge-dialog')), findsNothing);
  });

  testWidgets('says so when the hệ thống has merging off', (tester) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..mergeEnabled = false;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'merge-source-S02');
    expect(find.byKey(const Key('merge-off')), findsOneWidget);
    expect(find.byKey(const Key('merge-confirm')), findsNothing);
  });
}

void _historyTests() {
  testWidgets('the transfer history names a merge as one', (tester) async {
    final api = CashierApi()..addDineIn(code: 'ORD-1');
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'merge-source-S02');
    await _tap(tester, 'merge-confirm');

    await _tap(tester, 'cashier-table-actions');
    await _tap(tester, 'cashier-transfer');
    await _tap(tester, 'transfer-history');
    expect(find.text('Gộp S02 vào S01'), findsOneWidget);
  });
}
