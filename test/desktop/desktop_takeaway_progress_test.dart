import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_takeaway_test.dart' show openTakeaway, selectOrder;

Future<void> _open(WidgetTester tester, CashierApi api) async {
  await pumpCashier(tester, api: api, payments: true);
  await openTakeaway(tester);
  await selectOrder(tester, 'TA-001');
}

Finder _in(String parent, String child) =>
    find.descendant(of: find.byKey(Key(parent)), matching: find.text(child));

Color? _bar(WidgetTester tester, String key) =>
    (tester.widget<Container>(find.byKey(Key(key))).color);

void main() {
  group('the progress of a takeaway or counter order', () {
    testWidgets(
      'an order the Bar is brewing shows the four steps up to brewing',
      (tester) async {
        await _open(tester, CashierApi()..addTakeaway(status: 'Preparing'));
        expect(find.byKey(const Key('takeaway-progress')), findsOneWidget);
        for (final label in [
          'Đã gửi Barista',
          'Đang pha chế',
          'Đã hoàn tất',
          'Đã phục vụ',
        ]) {
          expect(_in('takeaway-progress', label), findsWidgets);
        }
        // Brewing is the step reached: the bar to it is filled and the bar after it is not.
        final filled = _bar(tester, 'step-0-after');
        expect(_bar(tester, 'step-1-before'), filled);
        expect(_bar(tester, 'step-1-after'), isNot(filled));
      },
    );

    testWidgets('a counter order that is ready reaches the third step', (
      tester,
    ) async {
      await _open(
        tester,
        CashierApi()..addTakeaway(status: 'Ready', counter: true),
      );
      final filled = _bar(tester, 'step-0-after');
      expect(_bar(tester, 'step-1-after'), filled);
      expect(_bar(tester, 'step-2-before'), filled);
      expect(_bar(tester, 'step-2-after'), isNot(filled));
    });

    testWidgets('a handed-over order reaches the last step', (tester) async {
      await _open(
        tester,
        CashierApi()..addTakeaway(status: 'Ready', delivered: true),
      );
      final filled = _bar(tester, 'step-0-after');
      expect(_bar(tester, 'step-2-after'), filled);
      expect(_bar(tester, 'step-3-before'), filled);
    });

    testWidgets('a cancelled order shows no progress', (tester) async {
      await _open(tester, CashierApi()..addTakeaway(status: 'Cancelled'));
      expect(find.byKey(const Key('takeaway-title')), findsOneWidget);
      expect(find.byKey(const Key('takeaway-progress')), findsNothing);
    });
  });
}
