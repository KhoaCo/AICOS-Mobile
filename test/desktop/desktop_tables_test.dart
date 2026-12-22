import 'package:aicos_mobile/desktop/table_activity.dart';
import 'package:aicos_mobile/desktop/table_floor_plan.dart';
import 'package:aicos_mobile/desktop/table_state.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;

Map<String, dynamic> tableJson(
  String code, {
  int? x,
  Object? y,
  String area = 'area-1',
}) => {
  'id': 'id-$code',
  'tableCode': code,
  'areaId': area,
  'areaName': 'Khu $area',
  'branchId': 'branch-id',
  'capacity': 4,
  'status': 'Available',
  'qrToken': 'token',
  'positionX': ?x,
  'positionY': ?y,
};

MainTableArea areaOf(
  List<Map<String, dynamic>> tables, {
  List<Object?> facilities = const [],
}) => MainTableArea.fromJson({
  'id': 'area-1',
  'name': 'Khu 1',
  'tables': tables,
  'facilities': facilities,
});

Map<String, dynamic> facility(String type, int x, int y, int w, int h) => {
  'type': type,
  'positionX': x,
  'positionY': y,
  'width': w,
  'height': h,
};

MainOrder orderAt(
  String code,
  DateTime created, {
  DateTime? ready,
  DateTime? delivered,
}) => MainOrder.fromJson({
  'id': 'o-$code',
  'orderCode': code,
  'status': 'Ready',
  'paymentStatus': 'Unpaid',
  'type': 'DineIn',
  'finalAmount': 45000,
  'createdAtUtc': created.toUtc().toIso8601String(),
  'readyAtUtc': ?ready?.toUtc().toIso8601String(),
  'deliveredAtUtc': ?delivered?.toUtc().toIso8601String(),
  'items': [
    {'quantity': 2, 'productName': 'Phin'},
  ],
});

MainTableSession sessionAt(DateTime opened, {DateTime? billAsked}) =>
    MainTableSession.fromJson({
      'id': 's',
      'tableId': 't',
      'tableCode': 'S01',
      'openedAtUtc': opened.toUtc().toIso8601String(),
      'due': 45000,
      'billRequestedAtUtc': billAsked?.toUtc().toIso8601String(),
    });

void main() {
  group('the floor plan of an area', () {
    test('keeps only the part of the grid that is used, from the top-left', () {
      final plan = TableFloorPlan.of(
        areaOf([
          tableJson('A', x: 5, y: 3),
          tableJson('B', x: 7, y: 3),
          tableJson('C', x: 5, y: 4),
        ]),
      );
      expect(plan.hasPlan, isTrue);
      expect((plan.columns, plan.rows), (3, 2));
      expect(
        [for (final p in plan.placed) (p.table.code, p.column, p.row)],
        [('A', 0, 0), ('B', 2, 0), ('C', 0, 1)],
      );
    });

    test('a facility widens the plan with every cell it covers', () {
      final plan = TableFloorPlan.of(
        areaOf(
          [tableJson('A', x: 0, y: 0)],
          facilities: [facility('Bar', 1, 0, 2, 3)],
        ),
      );
      expect((plan.columns, plan.rows), (3, 3));
      final bar = plan.facilities.single;
      expect((bar.column, bar.row, bar.columns, bar.rows), (1, 0, 2, 3));
    });

    test(
      'a plan the website saved in layout units (40 to a cell) is read as the website draws it, from the top-left corner',
      () {
        // As saved on Railway for Quận 1, Tầng trệt: tables in layout units, facilities in cells.
        final plan = TableFloorPlan.of(
          areaOf(
            [
              tableJson('A01', x: 200, y: 210),
              tableJson('A03', x: 30, y: 210),
              tableJson('T3', x: 60, y: 40),
            ],
            facilities: [facility('Outdoor', 0, 5, 11, 4)],
          ),
        );
        expect(
          [for (final p in plan.placed) (p.table.code, p.column, p.row)],
          [('A01', 5, 5.25), ('A03', 0.75, 5.25), ('T3', 1.5, 1)],
        );
        final zone = plan.facilities.single;
        expect((zone.column, zone.row, zone.columns, zone.rows), (0, 5, 11, 4));
        expect(zone.cellKey, '0-5');
        // The website's floor: 440 x 360 layout units. The tables are drawn as large as their neighbours allow.
        expect((plan.columns, plan.rows), (11, 9));
        expect(plan.tableSpan, maxTableSpan);
      },
    );

    test(
      'tables are drawn as large as their closest neighbours allow, never under a cell',
      () {
        final plan = TableFloorPlan.of(
          areaOf([
            tableJson('A', x: 140, y: 40),
            tableJson('B', x: 140, y: 110),
            tableJson('C', x: 300, y: 40),
          ]),
        );
        // A and B are 70 units (1.75 cells) apart down the floor.
        expect(plan.tableSpan, 1.75);
        final tight = TableFloorPlan.of(
          areaOf([tableJson('A', x: 40, y: 40), tableJson('B', x: 60, y: 40)]),
        );
        expect(tight.tableSpan, 1);
        final cells = TableFloorPlan.of(
          areaOf([tableJson('A', x: 0, y: 0), tableJson('B', x: 3, y: 0)]),
        );
        expect(cells.tableSpan, 1);
      },
    );

    test('a facility saved in layout units is read as cells too', () {
      final plan = TableFloorPlan.of(
        areaOf(
          [tableJson('B01', x: 40, y: 80)],
          facilities: [facility('Bar', 120, 80, 80, 40)],
        ),
      );
      expect(plan.placed.single.column, 1);
      expect(plan.placed.single.row, 2);
      final bar = plan.facilities.single;
      expect((bar.column, bar.row, bar.columns, bar.rows), (3, 2, 2, 1));
      expect((plan.columns, plan.rows), (11, 9));
    });

    test('a floor larger than the website\'s grows to hold every table', () {
      final plan = TableFloorPlan.of(areaOf([tableJson('X', x: 600, y: 40)]));
      expect((plan.columns, plan.rows), (17, 9));
    });

    test('a table without a place, or on a taken cell, is never hidden', () {
      final plan = TableFloorPlan.of(
        areaOf([
          tableJson('A', x: 0, y: 0),
          tableJson('B', x: 0, y: 0),
          tableJson('C'),
          tableJson('D', x: 2, y: 'not a number'),
        ]),
      );
      expect(plan.placed.map((p) => p.table.code), ['A']);
      expect(plan.unplaced.map((t) => t.code), ['B', 'C', 'D']);
    });

    test('nothing placed means no plan, and every table is listed', () {
      final plan = TableFloorPlan.of(
        areaOf(
          [tableJson('A'), tableJson('B')],
          facilities: [facility('Bar', 0, 0, 1, 1)],
        ),
      );
      expect(plan.hasPlan, isFalse);
      expect(plan.unplaced.map((t) => t.code), ['A', 'B']);
      expect(plan.facilities, isEmpty);
    });

    test('a facility the hệ thống did not describe completely is left out', () {
      final area = areaOf(
        [tableJson('A', x: 0, y: 0)],
        facilities: [
          facility('Bar', 1, 0, 1, 1),
          {'type': 'Wc', 'positionX': 3, 'positionY': 0},
          facility('Stairs', 4, 0, 0, 1),
          'garbage',
        ],
      );
      expect(area.facilities.map((f) => f.type), ['Bar']);
    });

    test(
      'an older hệ thống that sends no places and no facilities still parses',
      () {
        final area = MainTableArea.fromJson({
          'id': 'a',
          'name': 'A',
          'tables': [tableJson('A')],
        });
        expect(area.facilities, isEmpty);
        expect(area.tables.single.placed, isFalse);
      },
    );
  });

  group('the history of a table', () {
    final t0 = DateTime(2026, 12, 4, 9);

    test('lists only what has a time, newest first', () {
      final events = tableActivity(
        session: sessionAt(t0, billAsked: t0.add(const Duration(minutes: 40))),
        orders: [
          orderAt(
            'DI-1',
            t0.add(const Duration(minutes: 5)),
            ready: t0.add(const Duration(minutes: 12)),
            delivered: t0.add(const Duration(minutes: 14)),
          ),
        ],
        bill: null,
      );
      expect(events.map((e) => e.kind), [
        TableActivityKind.billRequested,
        TableActivityKind.delivered,
        TableActivityKind.ready,
        TableActivityKind.ordered,
        TableActivityKind.opened,
      ]);
      expect(events.first.title, 'Khách xin tính tiền');
      expect(events[3].detail, '2 món · 45.000đ');
    });

    test('a session nobody ordered in is just its opening', () {
      final events = tableActivity(
        session: sessionAt(t0),
        orders: const [],
        bill: null,
      );
      expect(events.single.title, 'Mở phiên bàn S01');
    });

    test('events with the same time keep the order they happened in', () {
      final events = tableActivity(
        session: sessionAt(t0),
        orders: [orderAt('DI-1', t0)],
        bill: null,
      );
      // The order was sent at the moment the session opened: the order is the later step.
      expect(events.map((e) => e.kind), [
        TableActivityKind.ordered,
        TableActivityKind.opened,
      ]);
    });
  });

  group('how long a table has been in use', () {
    test('says it in minutes, then hours', () {
      expect(usageLabel(const Duration(seconds: 20)), 'Vừa mở');
      expect(usageLabel(const Duration(minutes: 12)), '12 phút');
      expect(usageLabel(const Duration(minutes: 65)), '1 giờ 05 phút');
      expect(usageLabel(const Duration(hours: 3)), '3 giờ 00 phút');
    });
  });

  group('the table screen', () {
    Future<void> openTables(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-tab-tables')));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    String text(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    testWidgets(
      'the header names the screen and the branch and shows three figures',
      (tester) async {
        await pumpCashier(tester);
        await openTables(tester);
        expect(text(tester, 'tables-title'), 'Sơ đồ bàn');
        expect(text(tester, 'tables-branch'), 'Chi nhánh thử');
        // S01 and S02 have guests; S04 is out of service, so 3 tables take orders.
        expect(text(tester, 'tables-kpi-open'), '2 / 3');
        expect(text(tester, 'tables-kpi-transactions'), '2');
        expect(text(tester, 'tables-kpi-collected'), '75.000đ');
        expect(find.text('không phải doanh thu thuần'), findsOneWidget);
      },
    );

    testWidgets('the legend lists the states in use and the two ways to draw', (
      tester,
    ) async {
      // The default tables include one out of service, so all five states are listed.
      await pumpCashier(tester);
      await openTables(tester);
      for (final state in TableState.legend) {
        expect(find.byKey(Key('tables-legend-${state.name}')), findsOneWidget);
      }
      expect(find.byKey(const Key('tables-mode-plan')), findsOneWidget);
      expect(find.byKey(const Key('tables-mode-grid')), findsOneWidget);
    });

    testWidgets(
      'a table is told apart by what the hệ thống says: free, guests, unpaid, out',
      (tester) async {
        final (_, session) = await pumpCashier(tester);
        expect(session, isNotNull);
        await openTables(tester);
        Finder chip(String code, String label) => find.descendant(
          of: find.byKey(Key('cashier-table-$code')),
          matching: find.text(label),
        );
        expect(chip('S01', 'Chưa thanh toán'), findsOneWidget); // due 90.000đ
        expect(
          chip('S02', 'Có khách'),
          findsOneWidget,
        ); // a session with nothing due
        expect(chip('S03', 'Trống'), findsOneWidget);
        expect(chip('S04', 'Ngừng phục vụ'), findsOneWidget);
        // The table whose guests asked for the bill carries the badge (and only that table).
        expect(find.byKey(const Key('table-bill-badge-S01')), findsOneWidget);
        expect(find.byKey(const Key('table-bill-badge-S02')), findsNothing);
      },
    );

    testWidgets(
      'a session whose orders were all cancelled is not "Có khách": the table is empty and says why',
      (tester) async {
        final api = CashierApi()..s2Orders = 0;
        await pumpCashier(tester, api: api);
        await openTables(tester);
        Finder chip(String code, String label) => find.descendant(
          of: find.byKey(Key('cashier-table-$code')),
          matching: find.text(label),
        );
        expect(chip('S02', 'Trống'), findsOneWidget);
        expect(chip('S02', 'Có khách'), findsNothing);
        expect(chip('S01', 'Chưa thanh toán'), findsOneWidget);
        // Only S01 has guests now (S04 is out of service).
        expect(text(tester, 'tables-kpi-open'), '1 / 3');
        await tapTable(tester, const Key('cashier-table-S02'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('table-empty-session')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('table-detail-session')),
            matching: find.text('Phiên không còn đơn'),
          ),
          findsOneWidget,
        );
        expect(find.text('Phiên đang mở'), findsNothing);
      },
    );

    testWidgets(
      'when the hệ thống does not say how many orders a session has, the table stays "Có khách"',
      (tester) async {
        final api = CashierApi()..s2Orders = null;
        await pumpCashier(tester, api: api);
        await openTables(tester);
        expect(
          find.descendant(
            of: find.byKey(const Key('cashier-table-S02')),
            matching: find.text('Có khách'),
          ),
          findsOneWidget,
        );
        expect(text(tester, 'tables-kpi-open'), '2 / 3');
      },
    );

    testWidgets('areas are tabs; a table of another area is on its own tab', (
      tester,
    ) async {
      await pumpCashier(tester, api: CashierApi()..secondArea = true);
      await openTables(tester);
      expect(find.byKey(const Key('tables-area-area-1')), findsOneWidget);
      expect(find.byKey(const Key('tables-area-area-2')), findsOneWidget);
      expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);
      expect(find.byKey(const Key('cashier-table-T201')), findsNothing);
      await tester.tap(find.byKey(const Key('tables-area-area-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-table-T201')), findsOneWidget);
      expect(find.byKey(const Key('cashier-table-S01')), findsNothing);
    });

    testWidgets(
      'an area with places is drawn as a plan; tables nobody placed stay in reach',
      (tester) async {
        await pumpCashier(tester, api: CashierApi()..placedTables = true);
        await openTables(tester);
        expect(find.byKey(const Key('table-floor-plan')), findsOneWidget);
        expect(find.byKey(const Key('facility-Bar-2-0')), findsOneWidget);
        // The toilet had no size, so it is not drawn.
        expect(find.byKey(const Key('facility-Wc-3-0')), findsNothing);
        for (final code in ['S01', 'S02', 'S03']) {
          expect(
            find.descendant(
              of: find.byKey(const Key('table-floor-plan')),
              matching: find.byKey(Key('cashier-table-$code')),
            ),
            findsOneWidget,
          );
        }
        expect(find.byKey(const Key('tables-unplaced')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('table-floor-plan')),
            matching: find.byKey(const Key('cashier-table-S04')),
          ),
          findsNothing,
        );
        expect(find.byKey(const Key('cashier-table-S04')), findsOneWidget);
        // The mark of a guest asking for the bill is on the plan too.
        expect(find.byKey(const Key('table-bill-badge-S01')), findsOneWidget);
        expect(find.byKey(const Key('table-bill-badge-S02')), findsNothing);
      },
    );

    testWidgets(
      'a plan the website saved in layout units shows every table and facility where the website draws them',
      (tester) async {
        await pumpCashier(tester, api: CashierApi()..layoutUnitsPlan = true);
        await openTables(tester);
        final plan = find.byKey(const Key('table-floor-plan'));
        expect(plan, findsOneWidget);
        expect(find.byKey(const Key('tables-unplaced')), findsNothing);
        final box = tester.getRect(plan);
        for (final code in [
          'A01', 'A02', 'A03', 'A04', 'A05', 'A06', 'T1', 'T2', 'T3', //
        ]) {
          final card = find.byKey(Key('cashier-table-$code'));
          expect(
            find.descendant(of: plan, matching: card),
            findsOneWidget,
            reason: code,
          );
          final r = tester.getRect(card);
          // A table is a card a cashier can read, inside the plan.
          expect(r.width, greaterThan(90), reason: code);
          expect(
            box.contains(r.topLeft) && box.contains(r.bottomRight),
            isTrue,
            reason: code,
          );
        }
        // A01 (200, 210) is right of A06 (120, 210) and level with it; A02 (200, 300) is below A01.
        final a01 = tester.getRect(find.byKey(const Key('cashier-table-A01')));
        final a06 = tester.getRect(find.byKey(const Key('cashier-table-A06')));
        final a02 = tester.getRect(find.byKey(const Key('cashier-table-A02')));
        expect(a01.left, greaterThan(a06.right));
        expect(a01.top, a06.top);
        expect(a02.top, greaterThan(a01.bottom));
        // The facilities are drawn as on the website: the bar, the toilets, the stairs.
        expect(find.byKey(const Key('facility-Bar-8-5')), findsOneWidget);
        expect(find.byKey(const Key('facility-Wc-9-7')), findsOneWidget);
        expect(find.byKey(const Key('facility-Stairs-1-4')), findsOneWidget);
      },
    );

    testWidgets('the grid switch lists every table as a card, plan or not', (
      tester,
    ) async {
      await pumpCashier(tester, api: CashierApi()..placedTables = true);
      await openTables(tester);
      await tester.tap(find.byKey(const Key('tables-mode-grid')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('table-floor-plan')), findsNothing);
      for (final code in ['S01', 'S02', 'S03', 'S04']) {
        expect(find.byKey(Key('cashier-table-$code')), findsOneWidget);
      }
    });

    testWidgets('an area without places falls back to the grid and says so', (
      tester,
    ) async {
      await pumpCashier(tester);
      await openTables(tester);
      expect(find.byKey(const Key('table-floor-plan')), findsNothing);
      expect(find.byKey(const Key('tables-no-plan')), findsOneWidget);
      expect(find.byKey(const Key('cashier-table-S03')), findsOneWidget);
    });

    testWidgets(
      'picking a table fills the detail: state, since when, how long, tabs',
      (tester) async {
        await pumpCashier(tester);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(text(tester, 'table-detail-title'), 'Bàn S01');
        expect(find.byKey(const Key('table-detail-state')), findsOneWidget);
        expect(
          text(tester, 'table-detail-usage'),
          'Thời gian sử dụng: 30 phút',
        );
        expect(find.textContaining('Thời gian mở'), findsOneWidget);
        for (final tab in TableDetailTab.values) {
          expect(
            find.byKey(Key('cashier-detail-tab-${tab.name}')),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'the overview has the order cards, the totals and the rules note',
      (tester) async {
        // The bill of the fake names its order ORD-1.
        await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.textContaining('Phin Sữa Đá'), findsOneWidget);
        expect(find.text('Size M · 50% đường'), findsOneWidget);
        expect(
          find.text('Sẵn sàng phục vụ'),
          findsOneWidget,
        ); // the state of its order
        expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);
        expect(text(tester, 'bill-total'), '90.000đ');
        expect(text(tester, 'bill-due'), '90.000đ');
        expect(find.byKey(const Key('table-rules-note')), findsOneWidget);
        expect(
          find.textContaining(
            'Tiền chỉ được tính là đã thu khi hệ thống xác nhận',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'a session the hệ thống holds offers no more drinks or discount',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(code: 'ORD-1')
          ..s1Locked = true;
        await pumpCashier(tester, api: api);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('table-locked-note')), findsOneWidget);
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('cashier-start-order')),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<OutlinedButton>(find.byKey(const Key('cashier-discount')))
              .onPressed,
          isNull,
        );
        expect(find.byKey(const Key('bill-discount-edit')), findsNothing);
      },
    );

    testWidgets('a bill asked for says how the guest will pay', (tester) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..billMethod = 'Transfer';
      await pumpCashier(tester, api: api);
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      await showDetailTab(tester, 'history');
      // The header chip and the history entry both say it; without a method they say only that the guest asked.
      expect(find.text('Khách xin tính tiền · Chuyển khoản'), findsNWidgets(1));
      expect(find.text('Khách xin tính tiền · chuyển khoản'), findsOneWidget);
    });

    testWidgets(
      'the order tab lists the orders; the history tab lists what has a time',
      (tester) async {
        await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        await showDetailTab(tester, 'orders');
        expect(find.byKey(const Key('session-order-ORD-1')), findsOneWidget);
        expect(find.byKey(const Key('table-bill-totals')), findsNothing);
        await showDetailTab(tester, 'history');
        expect(find.byKey(const Key('table-history')), findsOneWidget);
        expect(find.text('Mở phiên bàn S01'), findsOneWidget);
        // The header chip and the history entry both say it.
        expect(find.text('Khách xin tính tiền'), findsNWidgets(2));
        expect(find.text('Gửi đơn ORD-1'), findsOneWidget);
        expect(find.byKey(const Key('table-history-note')), findsOneWidget);
        await showDetailTab(tester, 'overview');
        expect(find.byKey(const Key('table-bill-totals')), findsOneWidget);
      },
    );

    testWidgets(
      'a table without a session has no tabs, only the way to start an order',
      (tester) async {
        await pumpCashier(tester);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S03'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('cashier-detail-tab-history')),
          findsNothing,
        );
        expect(find.byKey(const Key('cashier-start-order')), findsOneWidget);
        expect(find.text('Tạo đơn'), findsOneWidget);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(find.byKey(const Key('cashier-close-session')), findsNothing);
      },
    );

    testWidgets('a table out of service has no order button', (tester) async {
      await pumpCashier(tester);
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S04'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-start-order')), findsNothing);
      expect(text(tester, 'table-detail-title'), 'Bàn S04');
    });

    testWidgets(
      'the buttons of an unpaid bill: order more, discount, pay, look, estimate; invoice and close are off',
      (tester) async {
        await pumpCashier(tester, payments: true);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.text('Gọi thêm món'), findsOneWidget);
        expect(find.byKey(const Key('cashier-discount')), findsOneWidget);
        expect(find.byKey(const Key('cashier-pay-menu')), findsOneWidget);
        expect(find.byKey(const Key('cashier-bill-detail')), findsOneWidget);
        bool on(String key) =>
            tester.widget<ButtonStyleButton>(find.byKey(Key(key))).onPressed !=
            null;
        expect(on('cashier-receipt'), isTrue);
        expect(on('cashier-close-session'), isFalse);
      },
    );

    testWidgets(
      '"Thanh toán" opens a menu with cash, payOS QR and transfer; nothing is sent by opening it',
      (tester) async {
        final (api, _) = await pumpCashier(tester, payments: true);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('cashier-collect-cash')), findsNothing);
        await openPayMenu(tester);
        expect(find.byKey(const Key('cashier-collect-cash')), findsOneWidget);
        expect(find.byKey(const Key('cashier-create-qr')), findsOneWidget);
        expect(
          find.byKey(const Key('cashier-collect-transfer')),
          findsOneWidget,
        );
        expect(find.text('Tiền mặt · 90.000đ'), findsOneWidget);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('without a payOS channel the menu has no QR item', (
      tester,
    ) async {
      await pumpCashier(
        tester,
        api: CashierApi()..qrAvailable = false,
        payments: true,
      );
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      await openPayMenu(tester);
      expect(find.byKey(const Key('cashier-create-qr')), findsNothing);
      expect(find.byKey(const Key('cashier-collect-transfer')), findsOneWidget);
    });

    testWidgets('a build without payments has no pay menu', (tester) async {
      await pumpCashier(tester);
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
      expect(find.byKey(const Key('payments-disabled')), findsOneWidget);
    });

    testWidgets(
      'a paid bill: the invoice is on, the estimate is off, the table reads "Đã thanh toán"',
      (tester) async {
        final api = CashierApi()
          ..s1Paid = true
          ..s1Method = 'Cash'
          ..s1Tendered = 100000;
        await pumpCashier(tester, api: api, payments: true);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        bool on(String key) =>
            tester.widget<ButtonStyleButton>(find.byKey(Key(key))).onPressed !=
            null;
        expect(on('cashier-receipt'), isTrue);
        expect(find.byKey(const Key('cashier-pay-menu')), findsNothing);
        expect(find.byKey(const Key('cashier-discount')), findsNothing);
        expect(
          find.descendant(
            of: find.byKey(const Key('table-detail-state')),
            matching: find.text('Đã thanh toán'),
          ),
          findsOneWidget,
        );
        // The map card follows once the bill was read as paid.
        expect(
          find.descendant(
            of: find.byKey(const Key('cashier-table-S01')),
            matching: find.text('Đã thanh toán'),
          ),
          findsOneWidget,
        );
        await showDetailTab(tester, 'history');
        expect(find.textContaining('Đã thanh toán Tiền mặt'), findsOneWidget);
      },
    );

    testWidgets(
      'closing the session is on only when the bill is paid and the hệ thống allows it',
      (tester) async {
        final api = CashierApi()
          ..s1Paid = true
          ..s1Tendered = 100000
          ..allowClose();
        await pumpCashier(tester, api: api);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<OutlinedButton>(
                find.byKey(const Key('cashier-close-session')),
              )
              .onPressed,
          isNotNull,
        );
      },
    );

    Future<void> openBillDetail(WidgetTester tester) async {
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('cashier-bill-detail')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-bill-detail')));
      await tester.pumpAndSettle();
    }

    Finder inDialog(String key) => find.descendant(
      of: find.byKey(const Key('bill-detail-dialog')),
      matching: find.byKey(Key(key)),
    );

    testWidgets(
      'the bill dialog of an unpaid table: the lines under their order, the totals and what is still due',
      (tester) async {
        await pumpCashier(tester);
        await openBillDetail(tester);
        // The lines sit under the order that carried them, with the order's state.
        expect(inDialog('order-group-ORD-1'), findsOneWidget);
        expect(
          find.descendant(
            of: inDialog('order-group-ORD-1'),
            matching: find.textContaining('ORD-1'),
          ),
          findsOneWidget,
        );
        expect(tester.widget<Text>(inDialog('bill-total')).data, '90.000đ');
        expect(tester.widget<Text>(inDialog('bill-due')).data, '90.000đ');
        expect(inDialog('payment-paid'), findsNothing);
      },
    );

    testWidgets(
      'the discount can be opened from the Giảm giá line of the bill, only while it is unpaid',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        final edit = find.byKey(const Key('bill-discount-edit'));
        await tester.ensureVisible(edit);
        await tester.pump();
        expect(
          find.descendant(of: edit, matching: find.text('Áp dụng')),
          findsOneWidget,
        );
        await tester.tap(edit);
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.text('Giảm giá · Bàn S01'), findsOneWidget);
      },
    );

    testWidgets('a paid bill has no discount button on its Giảm giá line', (
      tester,
    ) async {
      final api = CashierApi()
        ..s1Paid = true
        ..s1Method = 'Cash'
        ..s1Tendered = 100000;
      await pumpCashier(tester, api: api);
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bill-discount-edit')), findsNothing);
    });

    testWidgets('the bill dialog has a button to print the bill', (
      tester,
    ) async {
      await pumpCashier(tester);
      await openBillDetail(tester);
      await tester.tap(inDialog('bill-detail-print'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Xem trước bill'), findsOneWidget);
    });
    testWidgets(
      'the bill dialog of a paid table owes nothing and shows how it was paid',
      (tester) async {
        final api = CashierApi()
          ..s1Paid = true
          ..s1Tendered = 100000;
        await pumpCashier(tester, api: api);
        await openBillDetail(tester);
        expect(tester.widget<Text>(inDialog('bill-due')).data, '0đ');
        final paid = find.descendant(
          of: find.byKey(const Key('bill-detail-dialog')),
          matching: find.byKey(const Key('payment-paid')),
        );
        expect(paid, findsOneWidget);
        expect(
          find.descendant(of: paid, matching: find.textContaining('Tiền mặt')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: paid, matching: find.text('Tiền thối 10.000đ')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '"Xem chi tiết Bill" shows every line and the totals, and closes',
      (tester) async {
        await pumpCashier(tester);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const Key('cashier-bill-detail')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('cashier-bill-detail')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('bill-detail-dialog')), findsOneWidget);
        expect(find.text('Bill bàn S01'), findsOneWidget);
        await tester.tap(find.byKey(const Key('bill-detail-close')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('bill-detail-dialog')), findsNothing);
      },
    );

    testWidgets('a resize keeps the area, the table and the tab', (
      tester,
    ) async {
      await pumpCashier(
        tester,
        api: CashierApi()
          ..secondArea = true
          ..placedTables = true,
      );
      await openTables(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      await showDetailTab(tester, 'history');
      // Narrow: one panel at a time. The detail is the one with the selection, on the same tab.
      tester.view.physicalSize = const Size(800, 700);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('table-history')), findsOneWidget);
      expect(find.byKey(const Key('cashier-detail-back')), findsOneWidget);
      await tester.tap(find.byKey(const Key('cashier-detail-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tables-area-area-2')));
      await tester.pumpAndSettle();
      // Wide again: the other area is still open.
      tester.view.physicalSize = const Size(1366, 768);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-table-T201')), findsOneWidget);
      expect(find.byKey(const Key('cashier-table-S01')), findsNothing);
    });

    testWidgets(
      'the detail tab goes back to the overview when another table is picked',
      (tester) async {
        await pumpCashier(tester);
        await openTables(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        await tester.pumpAndSettle();
        await showDetailTab(tester, 'history');
        await tapTable(tester, const Key('cashier-table-S02'));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('table-history')), findsNothing);
      },
    );

    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.3, 1.6]) {
        testWidgets('the table screen fits at ${entry.key} with text x$scale', (
          tester,
        ) async {
          final (_, _) = await pumpCashier(
            tester,
            api: CashierApi()
              ..secondArea = true
              ..placedTables = true,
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
          // The pay button is reachable (scrolling when the window is short) and its menu opens.
          await openPayMenu(tester);
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('cashier-collect-cash')), findsOneWidget);
        });
      }
    }
  });
}
