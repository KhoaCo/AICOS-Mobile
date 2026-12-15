import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_order_main_test.dart' show openTables;

void main() {
  testWidgets(
    'the table menu offers merge and moving, not splitting or seating',
    (tester) async {
      await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      final actions = find.byKey(const Key('cashier-table-actions'));
      expect(actions, findsOneWidget);
      await tester.tap(actions);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-merge')), findsOneWidget);
      expect(find.byKey(const Key('cashier-move-items')), findsOneWidget);
      expect(find.byKey(const Key('cashier-split')), findsNothing);
      expect(find.byKey(const Key('cashier-seating')), findsNothing);
    },
  );
}
