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
  await _tap(tester, 'cashier-seating');
  expect(find.byKey(const Key('seating-dialog')), findsOneWidget);
}

void main() {
  testWidgets('the button is on a table with a session only', (tester) async {
    await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
    await _openTable(tester, 'S01');
    expect(find.byKey(const Key('cashier-table-actions')), findsOneWidget);
    await tapTable(tester, const Key('cashier-table-S03'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cashier-seating')), findsNothing);
  });

  testWidgets('offers the other tables with guests and nothing else', (
    tester,
  ) async {
    final api = CashierApi()..addDineIn(code: 'ORD-1');
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('seating-note')), findsOneWidget);
    expect(find.byKey(const Key('seating-target-S02')), findsOneWidget);
    expect(find.byKey(const Key('seating-target-S01')), findsNothing);
    expect(find.byKey(const Key('seating-target-S03')), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('seating-confirm')))
          .onPressed,
      isNull,
    );
    await _tap(tester, 'seating-close');
    expect(api.seatingCalls, ['GET s1']);
  });

  testWidgets('seats two tables together and each keeps its own bill', (
    tester,
  ) async {
    final api = CashierApi()..addDineIn(code: 'ORD-1');
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'seating-target-S02');
    expect(find.byKey(const Key('seating-summary')), findsOneWidget);
    await _tap(tester, 'seating-confirm');

    expect(api.seatingCalls, ['GET s1', 'POST s1']);
    expect(api.seatingGroup, {'s1', 's2'});
    expect(find.byKey(const Key('seating-dialog')), findsNothing);
    expect(
      find.text('Đã ghép: S01 + S02. Mỗi bàn vẫn thanh toán riêng.'),
      findsOneWidget,
    );
    // Opening it again shows the group and nobody left to add.
    await _open(tester);
    expect(find.text('Đang ghép: S01 + S02'), findsOneWidget);
    expect(find.byKey(const Key('seating-no-target')), findsOneWidget);
    expect(find.byKey(const Key('seating-leave')), findsOneWidget);
  });

  testWidgets('takes the table out of its group', (tester) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..seatingGroup.addAll(['s1', 's2']);
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.text('Đang ghép: S01 + S02'), findsOneWidget);
    await _tap(tester, 'seating-leave');
    expect(api.seatingCalls.last, 'DELETE s1');
    expect(api.seatingGroup, isEmpty);
    expect(find.text('Đã gỡ ghép bàn S01.'), findsOneWidget);
  });

  testWidgets('says so when the hệ thống has not turned it on', (tester) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..seatingEnabled = false;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    expect(find.byKey(const Key('seating-off')), findsOneWidget);
    expect(find.byKey(const Key('seating-confirm')), findsNothing);
    expect(api.seatingCalls, ['GET s1']);
  });

  testWidgets('a refusal says why and keeps the dialog open', (tester) async {
    final api = CashierApi()
      ..addDineIn(code: 'ORD-1')
      ..refuseNextSeatingWith = 409;
    await pumpCashier(tester, api: api);
    await _openTable(tester, 'S01');
    await _open(tester);
    await _tap(tester, 'seating-target-S02');
    await _tap(tester, 'seating-confirm');
    expect(find.byKey(const Key('seating-problem')), findsOneWidget);
    expect(find.textContaining('Phiên đã thay đổi'), findsOneWidget);
    expect(api.seatingGroup, isEmpty);
    expect(find.byKey(const Key('seating-dialog')), findsOneWidget);
    // Trying again works.
    await _tap(tester, 'seating-confirm');
    expect(api.seatingGroup, {'s1', 's2'});
  });
}
