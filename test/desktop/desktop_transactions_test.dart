import 'package:aicos_mobile/desktop/desktop_reports_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_reports_test.dart' show answer, vn, Row3;
import 'desktop_test_helpers.dart' show windowSizes;

/// Records what the app puts on the clipboard.
List<String> captureClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

void main() {
  group('the transaction list of the controller', () {
    late DesktopReportsController reports;
    List<Row3> rows = [];

    setUp(() {
      rows = [];
      reports = DesktopReportsController(
        // 4 December 2026, 17:00 in Vietnam.
        clock: () => DateTime.utc(2026, 12, 4, 10),
        read: (period) async => answer(period, rows),
      );
    });
    tearDown(() => reports.dispose());

    Future<void> loadWeek(List<Row3> data) async {
      rows = data;
      await reports.usePreset(ReportPreset.last7);
    }

    test(
      'the search finds a reference in any case, and an amount written either way',
      () async {
        await loadWeek([
          ('Cash', 50000, vn(12, 4, 9)),
          ('QR', 12000, vn(12, 4, 10)),
          ('QR', 7000, vn(12, 3, 10)),
        ]);
        // References are REF-0, REF-1, REF-2 (the newest first is index 0 of the data).
        reports.setSearch('ref-1');
        expect(reports.searchedRows.map((r) => r['amount']), [12000]);
        reports.setSearch('50.000');
        expect(reports.searchedRows.map((r) => r['amount']), [50000]);
        reports.setSearch('50000');
        expect(reports.searchedRows.map((r) => r['amount']), [50000]);
        reports.setSearch('50.000đ');
        expect(reports.searchedRows.map((r) => r['amount']), [50000]);
        reports.setSearch('  ');
        expect(reports.searchedRows, hasLength(3));
      },
    );

    test(
      'a reference with a digit does not find every amount with that digit',
      () async {
        await loadWeek([
          ('Cash', 10000, vn(12, 4, 9)),
          ('Cash', 20000, vn(12, 4, 10)),
          ('Cash', 31000, vn(12, 4, 11)),
        ]);
        reports.setSearch('REF-2');
        expect(reports.searchedRows.map((r) => r['amount']), [31000]);
        reports.setSearch('nothing like this');
        expect(reports.searchedRows, isEmpty);
      },
    );

    test('the search and the method filter work together', () async {
      await loadWeek([
        ('Cash', 10000, vn(12, 4, 9)),
        ('QR', 10000, vn(12, 4, 10)),
      ]);
      reports.setSearch('10000');
      expect(reports.searchedRows, hasLength(2));
      reports.setMethod(ReportMethod.qr);
      expect(reports.searchedRows.map((r) => r['method']), ['QR']);
    });

    test(
      'the list comes seven to a page, newest first; any change of the list goes back to the first page',
      () async {
        await loadWeek([
          for (var i = 0; i < 16; i++)
            (i.isEven ? 'Cash' : 'QR', 1000 + i, vn(12, 4, 8, i)),
        ]);
        expect(reports.pageCount, 3);
        expect(reports.pageRows.map((r) => r['amount']), [
          1015,
          1014,
          1013,
          1012,
          1011,
          1010,
          1009,
        ]);
        reports.setPage(2);
        expect(reports.pageRows.map((r) => r['amount']), [1001, 1000]);
        // Past the end stays on the last page; before the start on the first.
        reports.setPage(9);
        expect(reports.page, 2);
        reports.setPage(-3);
        expect(reports.page, 0);
        reports.setPage(1);
        reports.setSearch('ref');
        expect(reports.page, 0);
        reports.setPage(1);
        reports.setMethod(ReportMethod.cash);
        expect(reports.page, 0);
        expect(reports.pageCount, 2);
        reports.setPage(1);
        await reports.usePreset(ReportPreset.today);
        expect(reports.page, 0);
      },
    );

    test(
      'the open transaction goes when it is filtered out, and when another range is read',
      () async {
        await loadWeek([
          ('Cash', 1000, vn(12, 4, 9)),
          ('QR', 2000, vn(12, 4, 10)),
        ]);
        reports.select('e1');
        expect(reports.selected?['amount'], 2000);
        reports.setMethod(ReportMethod.cash);
        expect(reports.selected, isNull);
        reports.setMethod(ReportMethod.all);
        expect(reports.selected?['amount'], 2000);
        await reports.usePreset(ReportPreset.today);
        expect(reports.selectedId, isNull);
      },
    );
  });

  group('the transaction history screen', () {
    Future<void> openTab(WidgetTester tester, String tab) async {
      await tester.ensureVisible(find.byKey(Key('cashier-tab-$tab')));
      await tester.pump();
      await tester.tap(find.byKey(Key('cashier-tab-$tab')));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    CashierApi withRows() => CashierApi()
      ..collectionRows = [
        ('Cash', 20000, DateTime.now()),
        ('QR', 30000, DateTime.now().add(const Duration(seconds: 1))),
        ('Transfer', 5000, DateTime.now().add(const Duration(seconds: 2))),
      ];

    String text(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    testWidgets('the total sits at the right edge of the list card', (
      tester,
    ) async {
      await pumpCashier(tester, api: withRows(), size: const Size(1600, 1000));
      await openTab(tester, 'transactions');
      final titles = tester.getRect(find.byKey(const Key('tx-titles')));
      final summary = tester.getTopRight(find.byKey(const Key('tx-summary')));
      // The titles have the same 16px margin as the header above them.
      expect(summary.dx, closeTo(titles.right - 16, 1));
    });

    testWidgets('the amount and the state keep a gap between them', (
      tester,
    ) async {
      await pumpCashier(tester, api: withRows(), size: const Size(1600, 1000));
      await openTab(tester, 'transactions');
      final row = find.byKey(const Key('tx-row-event-0'));
      final amount = find.descendant(of: row, matching: find.text('20.000đ'));
      final state = find.descendant(of: row, matching: find.text('Thành công'));
      expect(
        tester.getTopLeft(state).dx - tester.getTopRight(amount).dx,
        greaterThanOrEqualTo(24),
      );
    });

    testWidgets(
      'opening it reads today, lists every transaction under its day, and writes nothing',
      (tester) async {
        final api = withRows();
        await pumpCashier(tester, api: api);
        api.collectionQueries.clear();
        await openTab(tester, 'transactions');
        expect(api.collectionQueries, hasLength(1));
        expect(find.byKey(const Key('tx-row-event-0')), findsOneWidget);
        expect(find.byKey(const Key('tx-row-event-1')), findsOneWidget);
        expect(find.byKey(const Key('tx-row-event-2')), findsOneWidget);
        expect(text(tester, 'tx-summary'), 'Tổng 55.000đ');
        expect(text(tester, 'tx-showing'), 'Hiển thị 1–3 / 3 giao dịch');
        expect(find.byKey(const Key('tx-next')), findsNothing);
        expect(find.byKey(const Key('tx-detail')), findsNothing);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('it uses the range chosen in the report', (tester) async {
      final api = withRows();
      await pumpCashier(tester, api: api);
      await openTab(tester, 'reports');
      await tester.tap(find.byKey(const Key('report-preset-last7')));
      await settle(tester);
      await tester.pumpAndSettle();
      api.collectionQueries.clear();
      await openTab(tester, 'transactions');
      final q = api.collectionQueries.single;
      expect(
        DateTime.parse(q['to']!).difference(DateTime.parse(q['from']!)).inDays,
        7,
      );
      expect(find.text('7 ngày'), findsOneWidget);
    });

    testWidgets(
      'typing narrows the list and shows what matched; clearing brings everything back',
      (tester) async {
        await pumpCashier(tester, api: withRows());
        await openTab(tester, 'transactions');
        await tester.enterText(find.byKey(const Key('tx-search')), 'ref-1');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tx-row-event-0')), findsNothing);
        expect(find.byKey(const Key('tx-row-event-1')), findsOneWidget);
        expect(text(tester, 'tx-summary'), 'Tổng 30.000đ');
        await tester.enterText(find.byKey(const Key('tx-search')), 'zzz');
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tx-empty')), findsOneWidget);
        expect(text(tester, 'tx-empty'), 'Không có giao dịch khớp.');
        await tester.tap(find.byKey(const Key('tx-search-clear')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tx-row-event-0')), findsOneWidget);
        expect(find.byKey(const Key('tx-search-clear')), findsNothing);
      },
    );

    testWidgets(
      'the "Khác" chip is only there when something was paid another way',
      (tester) async {
        final api = CashierApi()
          ..collectionRows = [
            ('Cash', 20000, DateTime.now()),
            ('QR', 3000, DateTime.now()),
          ];
        await pumpCashier(tester, api: api);
        await openTab(tester, 'transactions');
        expect(find.text('Tất cả (2)'), findsOneWidget);
        expect(find.byKey(const Key('report-method-other')), findsNothing);
      },
    );

    testWidgets('a method chip narrows the list too', (tester) async {
      await pumpCashier(tester, api: withRows());
      await openTab(tester, 'transactions');
      await tester.tap(find.byKey(const Key('report-method-cash')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tx-row-event-0')), findsOneWidget);
      expect(find.byKey(const Key('tx-row-event-1')), findsNothing);
    });

    testWidgets(
      'a transaction opens in the detail beside the list, and can be copied',
      (tester) async {
        final copied = captureClipboard(tester);
        await pumpCashier(tester, api: withRows());
        await openTab(tester, 'transactions');
        expect(find.text('Chọn một giao dịch'), findsOneWidget);
        await tester.tap(find.byKey(const Key('tx-row-event-1')));
        await tester.pumpAndSettle();
        expect(find.text('Chọn một giao dịch'), findsNothing);
        expect(text(tester, 'tx-detail-amount'), '30.000đ');
        expect(
          find.descendant(
            of: find.byKey(const Key('tx-detail-status')),
            matching: find.text('Thành công'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('tx-back')), findsNothing);
        await tester.tap(find.byKey(const Key('tx-copy')));
        await tester.pumpAndSettle();
        expect(copied, ['REF-1']);
      },
    );

    String selectable(WidgetTester tester, String key) =>
        tester.widget<SelectableText>(find.byKey(Key(key))).data!;

    testWidgets('the method counts and what each transaction was for', (
      tester,
    ) async {
      await pumpCashier(tester, api: withRows());
      await openTab(tester, 'transactions');
      expect(find.text('Tất cả (3)'), findsOneWidget);
      expect(find.text('Tiền mặt (1)'), findsOneWidget);
      expect(find.text('QR (1)'), findsOneWidget);
      // Three paid ways: the third one gets its chip only because something was paid so.
      expect(find.text('Khác (1)'), findsOneWidget);
      // Event 0 is a table bill, event 1 an order, event 2 says nothing.
      await tester.tap(find.byKey(const Key('tx-row-event-0')));
      await tester.pumpAndSettle();
      expect(selectable(tester, 'tx-kind'), 'Bill phiên bàn');
      expect(find.byKey(const Key('tx-recovered')), findsNothing);
      expect(find.byKey(const Key('tx-qr-note')), findsNothing);
      await tester.tap(find.byKey(const Key('tx-row-event-1')));
      await tester.pumpAndSettle();
      expect(selectable(tester, 'tx-kind'), 'Đơn hàng');
      expect(find.byKey(const Key('tx-qr-note')), findsOneWidget);
      await tester.tap(find.byKey(const Key('tx-row-event-2')));
      await tester.pumpAndSettle();
      expect(selectable(tester, 'tx-kind'), '—');
      expect(text(tester, 'tx-recovered'), 'Phục hồi đối soát');
    });

    testWidgets('the detail names the shift and cashier it was taken in', (
      tester,
    ) async {
      await pumpCashier(tester, api: withRows());
      await openTab(tester, 'transactions');
      // Event 0 carries a shift, event 1 does not.
      await tester.tap(find.byKey(const Key('tx-row-event-0')));
      await tester.pumpAndSettle();
      expect(selectable(tester, 'tx-shift'), 'CA-TEST');
      expect(selectable(tester, 'tx-cashier'), 'Thu ngân thử nghiệm');
      await tester.tap(find.byKey(const Key('tx-row-event-1')));
      await tester.pumpAndSettle();
      // A collection with no shift and no cashier (a QR, a transfer) says why the lines are empty.
      expect(selectable(tester, 'tx-shift'), 'Không thuộc ca nào');
      expect(
        selectable(tester, 'tx-cashier'),
        'Không có (khách trả qua cổng thanh toán)',
      );
    });

    testWidgets('cash taken with no shift open still names its cashier', (
      tester,
    ) async {
      await pumpCashier(tester, api: withRows());
      await openTab(tester, 'transactions');
      await tester.tap(find.byKey(const Key('tx-row-event-2')));
      await tester.pumpAndSettle();
      expect(selectable(tester, 'tx-shift'), 'Không thuộc ca nào');
      expect(selectable(tester, 'tx-cashier'), 'Thu ngân thử nghiệm');
    });

    testWidgets('a shift the list does not hold is read by its id', (
      tester,
    ) async {
      final api = withRows()..collectionShiftUnlisted = true;
      await pumpCashier(tester, api: api);
      await openTab(tester, 'transactions');
      await tester.tap(find.byKey(const Key('tx-row-event-0')));
      await tester.pumpAndSettle();
      expect(selectable(tester, 'tx-shift'), 'CA-OLD');
      expect(selectable(tester, 'tx-cashier'), 'Thu ngân thử nghiệm');
    });

    testWidgets('the eye opens a row, and "Xem hóa đơn" goes to the invoices', (
      tester,
    ) async {
      // The eye is in the full table, which needs a wide window.
      await pumpCashier(tester, api: withRows(), size: const Size(1920, 1080));
      await openTab(tester, 'transactions');
      await tester.tap(find.byKey(const Key('tx-view-event-1')));
      await tester.pumpAndSettle();
      expect(text(tester, 'tx-detail-amount'), '30.000đ');
      // Event 2 is neither a bill nor an order: nothing to open.
      await tester.tap(find.byKey(const Key('tx-row-event-2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tx-open-orders')), findsNothing);
      await tester.tap(find.byKey(const Key('tx-row-event-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tx-open-orders')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tx-search')), findsNothing);
      expect(find.byKey(const Key('page-title')), findsOneWidget);
      expect(find.text('Hóa đơn'), findsWidgets);
    });

    testWidgets('more than seven transactions are paged', (tester) async {
      final api = CashierApi()
        ..collectionRows = [
          for (var i = 0; i < 10; i++)
            ('Cash', 1000 + i, DateTime.now().add(Duration(seconds: i))),
        ];
      await pumpCashier(tester, api: api);
      await openTab(tester, 'transactions');
      expect(text(tester, 'tx-showing'), 'Hiển thị 1–7 / 10 giao dịch');
      // The newest first: event 9 is on the first page, event 0 on the second.
      expect(find.byKey(const Key('tx-row-event-9')), findsOneWidget);
      expect(find.byKey(const Key('tx-row-event-0')), findsNothing);
      await tester.tap(find.byKey(const Key('tx-page-2')));
      await tester.pumpAndSettle();
      expect(text(tester, 'tx-showing'), 'Hiển thị 8–10 / 10 giao dịch');
      expect(find.byKey(const Key('tx-row-event-0')), findsOneWidget);
      expect(find.byKey(const Key('tx-row-event-9')), findsNothing);
      expect(
        tester.widget<IconButton>(find.byKey(const Key('tx-next'))).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const Key('tx-prev')));
      await tester.pumpAndSettle();
      expect(text(tester, 'tx-showing'), 'Hiển thị 1–7 / 10 giao dịch');
      // Searching goes back to the first page.
      await tester.tap(find.byKey(const Key('tx-next')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('tx-search')), 'ref');
      await tester.pumpAndSettle();
      expect(text(tester, 'tx-showing'), 'Hiển thị 1–7 / 10 giao dịch');
    });

    testWidgets('the range menu offers the ready-made ranges and the picker', (
      tester,
    ) async {
      final api = withRows();
      await pumpCashier(tester, api: api);
      await openTab(tester, 'transactions');
      expect(find.text('Hôm nay'), findsWidgets);
      api.collectionQueries.clear();
      await tester.tap(find.byKey(const Key('report-range')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-pick')), findsOneWidget);
      await tester.tap(find.byKey(const Key('report-preset-last30')));
      await settle(tester);
      await tester.pumpAndSettle();
      final q = api.collectionQueries.single;
      expect(
        DateTime.parse(q['to']!).difference(DateTime.parse(q['from']!)).inDays,
        30,
      );
      expect(find.text('30 ngày'), findsOneWidget);
    });

    testWidgets(
      'in a narrow window the detail replaces the list, and Back returns',
      (tester) async {
        await pumpCashier(tester, api: withRows(), size: const Size(800, 700));
        await openTab(tester, 'transactions');
        await tester.ensureVisible(find.byKey(const Key('tx-row-event-0')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('tx-row-event-0')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tx-detail')), findsOneWidget);
        expect(find.byKey(const Key('tx-search')), findsNothing);
        await tester.tap(find.byKey(const Key('tx-back')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tx-search')), findsOneWidget);
        expect(find.byKey(const Key('tx-detail')), findsNothing);
      },
    );

    testWidgets(
      'a single day with more than 100 does not offer "today" again',
      (tester) async {
        final api = withRows()..collectionsMore = 240;
        await pumpCashier(tester, api: api);
        await openTab(tester, 'transactions');
        expect(find.byKey(const Key('tx-partial')), findsOneWidget);
        expect(find.text('Chỉ hôm nay'), findsNothing);
      },
    );

    testWidgets(
      'a range with more than 100 transactions says so and offers today',
      (tester) async {
        final api = withRows()..collectionsMore = 240;
        await pumpCashier(tester, api: api);
        await openTab(tester, 'reports');
        await tester.tap(find.byKey(const Key('report-preset-last30')));
        await settle(tester);
        await tester.pumpAndSettle();
        await openTab(tester, 'transactions');
        expect(find.byKey(const Key('tx-partial')), findsOneWidget);
        expect(find.textContaining('240 giao dịch'), findsOneWidget);
        api.collectionQueries.clear();
        await tester.tap(find.text('Chỉ hôm nay'));
        await settle(tester);
        await tester.pumpAndSettle();
        final q = api.collectionQueries.single;
        expect(
          DateTime.parse(
            q['to']!,
          ).difference(DateTime.parse(q['from']!)).inDays,
          1,
        );
      },
    );

    testWidgets('a day with nothing says so', (tester) async {
      await pumpCashier(tester, api: CashierApi()..collectionsEmpty = true);
      await openTab(tester, 'transactions');
      expect(text(tester, 'tx-empty'), 'Chưa có giao dịch trong khoảng này.');
      expect(text(tester, 'tx-summary'), 'Tổng 0đ');
      expect(text(tester, 'tx-showing'), 'Hiển thị 0 giao dịch');
    });

    testWidgets('a hệ thống without the report explains it here too', (
      tester,
    ) async {
      await pumpCashier(tester, api: CashierApi()..collectionsFail = true);
      await openTab(tester, 'transactions');
      expect(find.byKey(const Key('report-error')), findsOneWidget);
      expect(find.byKey(const Key('tx-summary')), findsNothing);
    });

    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('the history fits at ${entry.key} with text x$scale', (
          tester,
        ) async {
          final api = CashierApi()
            ..collectionRows = [
              for (var i = 0; i < 12; i++)
                (
                  i.isEven ? 'Cash' : 'QR',
                  10000 + i * 1000,
                  DateTime.now().add(Duration(seconds: i)),
                ),
            ];
          await pumpCashier(
            tester,
            api: api,
            size: entry.value,
            textScale: scale,
          );
          await openTab(tester, 'transactions');
          expect(tester.takeException(), isNull);
          final row = find.byKey(const Key('tx-row-event-11'));
          await tester.ensureVisible(row);
          await tester.pump();
          await tester.tap(row);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('tx-detail')), findsOneWidget);
        });
      }
    }
  });
}
