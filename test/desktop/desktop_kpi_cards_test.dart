import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_shifts_notifications_test.dart' show openTab, withShifts;

/// The panel (card) a figure sits in.
Rect _card(WidgetTester tester, String valueKey) => tester.getRect(
  find
      .ancestor(
        of: find.byKey(Key(valueKey)),
        matching: find.byType(DecoratedBox),
      )
      .last,
);

void main() {
  group('the cards at the top of the pages', () {
    testWidgets('Ca thu ngân: four cards as tall as each other, side by side', (
      tester,
    ) async {
      await pumpCashier(
        tester,
        api: withShifts(),
        size: const Size(1600, 1000),
      );
      await openTab(tester, 'shifts');
      final cards = [
        for (final k in [
          'shifts-mine-opening',
          'shifts-mine-cash',
          'shifts-mine-expected',
          'shifts-mine-qr',
        ])
          _card(tester, k),
      ];
      // The QR card has two grey lines, the others one: they are still the same height and on one line.
      for (final c in cards) {
        expect(c.height, closeTo(cards.first.height, .5));
        expect(c.top, closeTo(cards.first.top, .5));
      }
    });

    testWidgets('Sơ đồ bàn: the three figures are cards of the same height', (
      tester,
    ) async {
      await pumpCashier(tester, size: const Size(1600, 1000));
      await openTab(tester, 'tables');
      final cards = [
        for (final k in [
          'tables-kpi-open',
          'tables-kpi-transactions',
          'tables-kpi-collected',
        ])
          _card(tester, k),
      ];
      for (final c in cards) {
        expect(c.height, closeTo(cards.first.height, .5));
        expect(c.top, closeTo(cards.first.top, .5));
      }
    });

    testWidgets('Báo cáo: the cards are as tall as each other, also two by two', (
      tester,
    ) async {
      for (final size in const [Size(1600, 1000), Size(800, 900)]) {
        await pumpCashier(tester, api: withShifts(), size: size);
        await openTab(tester, 'reports');
        final keys = [
          'report-total',
          'report-cash',
          'report-qr',
          'report-count',
        ];
        final cards = [for (final k in keys) _card(tester, k)];
        // Cards of one row share a height (two by two: the first pair and the second pair).
        if (size.width > 1200) {
          for (final c in cards) {
            expect(c.height, closeTo(cards.first.height, .5), reason: '$size');
          }
        } else {
          expect(cards[1].height, closeTo(cards[0].height, .5));
          expect(cards[3].height, closeTo(cards[2].height, .5));
          expect(cards[1].left, greaterThan(cards[0].left));
        }
      }
    });
  });
}
