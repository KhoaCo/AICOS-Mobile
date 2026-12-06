import 'package:aicos_mobile/desktop/table_state.dart';
import 'package:aicos_mobile/models/session_backend_bill.dart';
import 'package:aicos_mobile/widgets/desktop/order_group_card.dart';
import 'package:aicos_mobile/widgets/desktop/table_state_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;

Future<void> openTables(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
  await tester.pumpAndSettle();
}

CashierApi designApi() => CashierApi()
  ..mockupPlan = true
  ..addDineIn(code: 'ORD-1');

void main() {
  group('colours of the states', () {
    test('every state has its own colour and outline, as in the legend', () {
      expect({for (final s in TableState.values) s.color}, hasLength(5));
      expect({for (final s in TableState.values) s.border}, hasLength(5));
      // Amber is "has guests"; lilac is "still owes": a cashier must never mix them up.
      expect(TableState.occupied.color, isNot(TableState.unpaid.color));
    });
  });

  group('lines grouped by order', () {
    SessionBillReceiptLine line(String order, String name) =>
        SessionBillReceiptLine.fromJson({
          'orderCode': order,
          'name': name,
          'options': '',
          'quantity': 1,
          'unitPrice': 10000,
          'total': 10000,
        });

    test('one group per order, in the order the orders first appear', () {
      final groups = OrderGroupCard.group([
        line('B', 'a'),
        line('A', 'b'),
        line('B', 'c'),
      ]);
      expect(groups.keys, ['B', 'A']);
      expect(groups['B']!.map((l) => l.name), ['a', 'c']);
    });
  });

  group('the page', () {
    testWidgets('has its own header: the greeting gives way to it', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1366, 768));
      expect(find.byKey(const Key('cashier-greeting')), findsOneWidget);
      await openTables(tester);
      expect(find.byKey(const Key('cashier-greeting')), findsNothing);
      expect(find.byKey(const Key('tables-title')), findsOneWidget);
      // The shift, the connection, refresh and the bell moved into it, not lost.
      expect(find.byKey(const Key('cashier-refresh')), findsOneWidget);
      expect(find.byKey(const Key('cashier-bell')), findsOneWidget);
      expect(find.text('Đang mở ca'), findsOneWidget);
    });

    testWidgets('the header spans both panels', (tester) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1366, 768));
      await openTables(tester);
      final title = tester.getRect(find.byKey(const Key('tables-title')));
      final map = tester.getRect(find.byKey(const Key('tables-area-area-1')));
      final detail = tester.getRect(
        find.text('Chọn một bàn'),
      ); // the empty detail
      expect(title.bottom, lessThan(map.top));
      expect(title.bottom, lessThan(detail.top));
    });

    testWidgets(
      'the tabs, the legend and the switch share the top of the map',
      (tester) async {
        await pumpCashier(
          tester,
          api: designApi(),
          size: const Size(1920, 1080),
        );
        await openTables(tester);
        final tab = tester.getRect(find.byKey(const Key('tables-area-area-1')));
        final legend = tester.getRect(
          find.byKey(const Key('tables-legend-free')),
        );
        final mode = tester.getRect(find.byKey(const Key('tables-mode-plan')));
        expect((legend.center.dy - tab.center.dy).abs(), lessThan(8));
        expect((mode.center.dy - tab.center.dy).abs(), lessThan(8));
      },
    );

    testWidgets('"Ngừng phục vụ" is in the legend only when a table is out', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1920, 1080));
      await openTables(tester);
      for (final state in TableState.legend) {
        expect(
          find.byKey(Key('tables-legend-${state.name}')),
          state == TableState.outOfService ? findsNothing : findsOneWidget,
        );
      }
    });

    testWidgets(
      'the detail shows the session chip, the order count and the totals as designed',
      (tester) async {
        await pumpCashier(
          tester,
          api: designApi(),
          size: const Size(1920, 1080),
        );
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('table-detail-session')), findsOneWidget);
        expect(find.text('Phiên đang mở'), findsOneWidget);
        expect(find.textContaining('Chi tiết đơn ('), findsOneWidget);
        expect(find.textContaining('Tổng tiền món ('), findsOneWidget);
        expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);
        // On a large window the totals and the note stand side by side.
        final totals = tester.getRect(
          find.byKey(const Key('table-bill-totals')),
        );
        final note = tester.getRect(find.byKey(const Key('table-rules-note')));
        expect(note.left, greaterThan(totals.right - 1));
        expect((note.top - totals.top).abs(), lessThan(2));
      },
    );
  });

  group('the floor plan', () {
    testWidgets('fills the card: tables are bigger on a bigger window', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1920, 1080));
      await openTables(tester);
      final wide = tester.getSize(find.byKey(const Key('cashier-table-S01')));
      expect(wide.width, greaterThan(120));
      expect(wide.width, lessThanOrEqualTo(150));
    });

    testWidgets('is centred in the card when there is room', (tester) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1920, 1080));
      await openTables(tester);
      final plan = tester.getRect(find.byKey(const Key('table-floor-plan')));
      final tab = tester.getRect(find.byKey(const Key('tables-area-area-1')));
      final map = tester.getRect(find.byType(Scrollbar).first);
      expect(plan.center.dx, closeTo(map.center.dx, 20));
      expect(plan.left, greaterThan(tab.left));
    });

    testWidgets('a zone is a tint behind the tables and is named below', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1366, 768));
      await openTables(tester);
      expect(
        find.byKey(const Key('facility-AirConditioned-0-1')),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('table-floor-zones'))).data,
        contains('Khu máy lạnh'),
      );
      // The tables are still the ones to tap.
      expect(find.byKey(const Key('cashier-table-S05')), findsOneWidget);
    });

    testWidgets('the bar, toilets and entrance are blocks of the room', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1366, 768));
      await openTables(tester);
      for (final key in [
        'facility-Bar-0-0',
        'facility-Wc-4-1',
        'facility-Entrance-1-4',
      ]) {
        await tester.ensureVisible(find.byKey(Key(key)));
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
    });

    testWidgets('the chosen table has a tick and the others do not', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1366, 768));
      await openTables(tester);
      expect(find.byKey(const Key('table-selected-S01')), findsNothing);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      expect(find.byKey(const Key('table-selected-S01')), findsOneWidget);
      await tapTable(tester, const Key('cashier-table-S05'));
      await settle(tester);
      expect(find.byKey(const Key('table-selected-S01')), findsNothing);
      expect(find.byKey(const Key('table-selected-S05')), findsOneWidget);
    });

    testWidgets('each card names its state and shows what is still due', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1366, 768));
      await openTables(tester);
      final s01 = find.byKey(const Key('cashier-table-S01'));
      expect(
        find.descendant(of: s01, matching: find.text('Chưa thanh toán')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: s01, matching: find.text('90.000đ')),
        findsOneWidget,
      );
    });
  });

  group('the detail', () {
    testWidgets('three equal tabs, the chosen one filled', (tester) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1920, 1080));
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      final widths = [
        for (final t in TableDetailTab.values)
          tester.getSize(find.byKey(Key('cashier-detail-tab-${t.name}'))).width,
      ];
      expect(widths[0], closeTo(widths[1], 1));
      expect(widths[1], closeTo(widths[2], 1));
    });

    testWidgets('the times sit at the right of the table name', (tester) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1920, 1080));
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      final title = tester.getRect(find.byKey(const Key('table-detail-title')));
      final usage = tester.getRect(find.byKey(const Key('table-detail-usage')));
      expect(usage.center.dx, greaterThan(title.center.dx + 100));
    });

    testWidgets('the orders are grouped under their order code', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1920, 1080));
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('order-group-ORD-1')), findsOneWidget);
      expect(find.text('Đơn ORD-1'), findsOneWidget);
    });

    testWidgets('with room the buttons sit at the bottom, in rows', (
      tester,
    ) async {
      await pumpCashier(
        tester,
        api: designApi(),
        payments: true,
        size: const Size(1920, 1080),
      );
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      Rect r(String key) => tester.getRect(find.byKey(Key(key)));
      final pay = r('cashier-pay-menu');
      final detail = r('cashier-bill-detail');
      final order = r('cashier-start-order');
      final discount = r('cashier-discount');
      final close = r('cashier-close-session');
      // Pay and the bill sit side by side; order and discount do too; the order row is above the pay row.
      expect((pay.center.dy - detail.center.dy).abs(), lessThan(4));
      expect((order.center.dy - discount.center.dy).abs(), lessThan(4));
      expect(order.bottom, lessThanOrEqualTo(pay.top));
      // All of them are in view without scrolling, and the close button is the last row.
      expect(close.bottom, lessThanOrEqualTo(1080));
      expect(close.top, greaterThan(pay.bottom));
      // The buttons are pinned to the bottom of the panel, not left under a short list of orders.
      expect(close.bottom, greaterThan(1080 - 80));
    });

    testWidgets('a table with no session has only what a free table needs', (
      tester,
    ) async {
      await pumpCashier(tester, api: designApi(), size: const Size(1920, 1080));
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S05'));
      await settle(tester);
      expect(find.byKey(const Key('cashier-start-order')), findsOneWidget);
      expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
      expect(find.byKey(const Key('cashier-close-session')), findsNothing);
      expect(find.text('Tạo đơn'), findsOneWidget);
    });
  });

  group('sizes', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.3, 1.6]) {
        testWidgets('the designed plan fits at ${entry.key} with text x$scale', (
          tester,
        ) async {
          await pumpCashier(
            tester,
            api: designApi(),
            payments: true,
            size: entry.value,
            textScale: scale,
          );
          await openTables(tester);
          expect(tester.takeException(), isNull);
          await tapTable(tester, const Key('cashier-table-S01'));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          for (final tab in ['orders', 'history', 'overview']) {
            await showDetailTab(tester, tab);
            expect(tester.takeException(), isNull, reason: tab);
          }
          // With the map beside the detail the chosen tile carries its tick; a narrow window shows the detail alone.
          expect(
            find.byKey(const Key('table-selected-S01')),
            entry.value.width >= 960 ? findsOneWidget : findsNothing,
          );
          expect(find.byKey(const Key('table-detail-title')), findsOneWidget);
          // The pay button can be reached.
          await openPayMenu(tester);
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('cashier-collect-cash')), findsOneWidget);
        });
      }
    }
  });
}
