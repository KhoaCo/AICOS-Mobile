import 'dart:async';

import 'package:aicos_mobile/desktop/desktop_reports_controller.dart';
import 'package:aicos_mobile/widgets/desktop/report_charts.dart';
import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/cashier_dashboard_data.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;
import 'desktop_transactions_test.dart' show captureClipboard;

typedef Row3 = (String, int, DateTime);

/// The Backend's answer for a period, built the way the real one is shaped.
CashierCollections answer(CashierPeriod period, List<Row3> rows, {int? more}) {
  int sum(bool Function(String) isMethod) =>
      rows.where((r) => isMethod(r.$1)).fold(0, (s, r) => s + r.$2);
  const qrMethods = {'QR', 'VietQR', 'Mock'};
  final cash = sum((m) => m == 'Cash') + (more == null ? 0 : 1000000);
  final qr = sum(qrMethods.contains);
  final other = sum((m) => m != 'Cash' && !qrMethods.contains(m));
  return CashierCollections.fromJson(
    {
      'branchId': 'branch-id',
      'from': period.from.toIso8601String(),
      'to': period.to.toIso8601String(),
      'confirmedCollected': cash + qr + other,
      'cashCollected': cash,
      'qrCollected': qr,
      'otherCollected': other,
      'transactions': more ?? rows.length,
      'metric': 'CONFIRMED_COLLECTIONS_NOT_NET_SALES',
      'hasMore': more != null,
      'rows': [
        for (final (i, r) in rows.indexed)
          {
            'eventId': 'e$i',
            'branchId': 'branch-id',
            'method': r.$1,
            'amount': r.$2,
            'reference': 'REF-$i',
            'paidAtUtc': r.$3.toUtc().toIso8601String(),
            'status': 'SUCCEEDED',
          },
      ],
    },
    'branch-id',
    period,
  );
}

/// A time of the Vietnamese day [day] at [hour]:[minute] (Vietnam is UTC+7).
DateTime vn(int month, int day, int hour, [int minute = 0]) => DateTime.utc(
  2026,
  month,
  day,
  hour,
  minute,
).subtract(const Duration(hours: 7));

void main() {
  group('the report controller', () {
    late List<CashierPeriod> asked;
    late DesktopReportsController reports;
    List<Row3> rows = [];

    setUp(() {
      asked = [];
      rows = [];
      reports = DesktopReportsController(
        // 4 December 2026, 17:00 in Vietnam.
        clock: () => DateTime.utc(2026, 12, 4, 10),
        read: (period) async {
          asked.add(period);
          return answer(period, rows);
        },
      );
    });
    tearDown(() => reports.dispose());

    test(
      'a range of 93 days is allowed, 94 is not, and so is one that ends before it starts',
      () {
        expect(
          DesktopReportsController.validateRange(
            DateTime(2026, 9, 2),
            DateTime(2026, 12, 3),
          ),
          isNull,
          reason: '2 Sep to 3 Dec is 93 days with both ends',
        );
        expect(
          DesktopReportsController.validateRange(
            DateTime(2026, 9, 1),
            DateTime(2026, 12, 3),
          ),
          'Chọn khoảng ngày không quá 93 ngày.',
        );
        expect(
          DesktopReportsController.validateRange(
            DateTime(2026, 12, 4),
            DateTime(2026, 12, 3),
          ),
          'Ngày kết thúc phải từ ngày bắt đầu trở đi.',
        );
        expect(
          DesktopReportsController.validateRange(
            DateTime(2026, 12, 3),
            DateTime(2026, 12, 3),
          ),
          isNull,
          reason: 'one day is a range',
        );
      },
    );

    test('a range that is not allowed is not read, and says why', () async {
      final ok = await reports.setRange(
        DateTime(2026, 1, 1),
        DateTime(2026, 12, 3),
      );
      expect(ok, isFalse);
      expect(asked, isEmpty);
      expect(reports.rangeMessage, 'Chọn khoảng ngày không quá 93 ngày.');
      // The range stays today by the controller's own clock (4 December 2026).
      expect(reports.period.first, DateTime.utc(2026, 12, 4));
      expect(reports.days, 1);
    });

    test(
      'an allowed range is read once, with the Vietnamese days it covers',
      () async {
        final ok = await reports.setRange(
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 30),
        );
        expect(ok, isTrue);
        expect(asked, hasLength(1));
        expect(asked.single.from, DateTime.utc(2026, 10, 31, 17));
        expect(asked.single.to, DateTime.utc(2026, 11, 30, 17));
        expect(reports.days, 30);
        expect(reports.preset, isNull);
        expect(reports.rangeMessage, isNull);
      },
    );

    test(
      'the ready-made ranges end today and start 0, 6, 29 days back or on the 1st',
      () async {
        Future<(int, int, int)> first(ReportPreset p) async {
          await reports.usePreset(p);
          final f = reports.period.first;
          return (f.month, f.day, reports.days);
        }

        expect(await first(ReportPreset.today), (12, 4, 1));
        expect(await first(ReportPreset.last7), (11, 28, 7));
        expect(await first(ReportPreset.last30), (11, 5, 30));
        expect(await first(ReportPreset.thisMonth), (12, 1, 4));
        expect(reports.period.last.day, 4);
        expect(reports.preset, ReportPreset.thisMonth);
      },
    );

    test(
      'the method filter changes the list, never the totals or the chart',
      () async {
        rows = [
          ('Cash', 20000, vn(12, 4, 9)),
          ('QR', 30000, vn(12, 4, 10)),
          ('Transfer', 5000, vn(12, 4, 11)),
        ];
        await reports.load();
        expect(reports.rows, hasLength(3));
        reports.setMethod(ReportMethod.qr);
        expect(reports.rows.map((r) => r['amount']), [30000]);
        expect(
          reports.buckets.map((b) => b.key),
          ['09', '10', '11'],
          reason:
              'the report page has no method filter, so its chart must not follow the one of the history',
        );
        reports.setMethod(ReportMethod.other);
        expect(reports.rows.map((r) => r['amount']), [5000]);
        reports.setMethod(ReportMethod.cash);
        expect(reports.rows.map((r) => r['amount']), [20000]);
        expect(reports.data!.total, 55000);
      },
    );

    test(
      'a single day is drawn by hour, newest transaction first in the list',
      () async {
        rows = [
          ('Cash', 10000, vn(12, 4, 9, 10)),
          ('Cash', 20000, vn(12, 4, 9, 50)),
          ('QR', 5000, vn(12, 4, 14)),
        ];
        await reports.load();
        expect(reports.buckets.map((b) => (b.key, b.amount, b.count)), [
          ('09', 30000, 2),
          ('14', 5000, 1),
        ]);
        expect(reports.rows.map((r) => r['amount']), [5000, 20000, 10000]);
      },
    );

    test(
      'a longer range is drawn by day, oldest first, skipping days with nothing',
      () async {
        rows = [
          ('Cash', 10000, vn(12, 3, 9)),
          ('QR', 7000, vn(12, 1, 23, 30)),
          ('Cash', 1000, vn(12, 3, 20)),
        ];
        await reports.setRange(DateTime(2026, 12, 1), DateTime(2026, 12, 4));
        expect(reports.buckets.map((b) => (b.label, b.amount)), [
          ('01/12', 7000),
          ('03/12', 11000),
        ]);
      },
    );

    test(
      'each bar is split into what was paid in cash, by QR and otherwise',
      () async {
        rows = [
          ('Cash', 10000, vn(12, 4, 9, 10)),
          ('QR', 20000, vn(12, 4, 9, 30)),
          ('Transfer', 5000, vn(12, 4, 9, 40)),
          ('Cash', 7000, vn(12, 4, 14)),
        ];
        await reports.load();
        expect(
          reports.buckets.map((b) => (b.key, b.cash, b.qr, b.other, b.amount)),
          [('09', 10000, 20000, 5000, 35000), ('14', 7000, 0, 0, 7000)],
        );
      },
    );

    test(
      'the share of a method is a whole percent of the total, 0 for nothing',
      () async {
        expect(reports.percentOf(5), 0, reason: 'nothing is read yet');
        rows = [('Cash', 10000, vn(12, 4, 9)), ('QR', 20000, vn(12, 4, 10))];
        await reports.load();
        expect(reports.percentOf(reports.data!.cash), 33);
        expect(reports.percentOf(reports.data!.qr), 67);
      },
    );

    test(
      'the newest transactions come first whatever the method filter says',
      () async {
        rows = [
          ('Cash', 1000, vn(12, 4, 8)),
          ('QR', 2000, vn(12, 4, 12)),
          ('Cash', 3000, vn(12, 4, 10)),
        ];
        await reports.load();
        reports.setMethod(ReportMethod.cash);
        expect(reports.recent(2).map((r) => r['amount']), [2000, 3000]);
      },
    );

    test(
      'the comparison reads the days right before, as many as the range has',
      () async {
        reports = DesktopReportsController(
          compare: true,
          clock: () => DateTime.utc(2026, 12, 4, 10),
          read: (period) async {
            asked.add(period);
            return answer(period, rows);
          },
        );
        await reports.usePreset(ReportPreset.last7);
        expect(asked, hasLength(2));
        expect(reports.days, 7);
        expect(asked.last.from, DateTime.utc(2026, 11, 20, 17));
        expect(asked.last.to, DateTime.utc(2026, 11, 27, 17));
        expect(reports.previousPeriod.first, DateTime.utc(2026, 11, 21));
        expect(reports.previousPeriod.last, DateTime.utc(2026, 11, 27));
      },
    );

    test('without the comparison switched on only the range is read', () async {
      await reports.load();
      expect(asked, hasLength(1));
      expect(reports.previous, isNull);
      expect(reports.changePercent, isNull);
    });

    test(
      'how much the total moved is a whole percent of what it was',
      () async {
        var before = 50000;
        final r = DesktopReportsController(
          compare: true,
          clock: () => DateTime.utc(2026, 12, 4, 10),
          read: (p) async {
            final isToday = !p.from.isBefore(DateTime.utc(2026, 12, 3, 17));
            return answer(p, [
              (
                'Cash',
                isToday ? 75000 : before,
                p.from.add(const Duration(hours: 1)),
              ),
            ]);
          },
        );
        await r.load();
        expect(r.changePercent, 50);
        before = 100000;
        await r.load();
        expect(r.changePercent, -25);
        before = 75000;
        await r.load();
        expect(r.changePercent, 0);
        r.dispose();
      },
    );

    test(
      'nothing collected before, or a comparison that fails, shows no percentage and no error',
      () async {
        var fail = false;
        final r = DesktopReportsController(
          compare: true,
          clock: () => DateTime.utc(2026, 12, 4, 10),
          read: (p) async {
            final isToday = !p.from.isBefore(DateTime.utc(2026, 12, 3, 17));
            if (!isToday && fail) {
              throw const MainBackendException('x', statusCode: 500);
            }
            return answer(p, [if (isToday) ('Cash', 9000, vn(12, 4, 9))]);
          },
        );
        await r.load();
        expect(r.previous!.total, 0);
        expect(
          r.changePercent,
          isNull,
          reason: 'a percentage of nothing is meaningless',
        );
        fail = true;
        await r.load();
        expect(r.previous, isNull);
        expect(r.changePercent, isNull);
        expect(r.error, isNull);
        expect(r.data!.total, 9000);
        r.dispose();
      },
    );

    test(
      'the CSV has the totals, then the transactions newest first',
      () async {
        rows = [('Cash', 1000, vn(12, 4, 8)), ('QR', 2000, vn(12, 4, 12, 30))];
        await reports.load();
        expect(reports.toCsv().split('\r\n'), [
          'Báo cáo khoản thu đã xác nhận,04/12/2026 – 04/12/2026',
          'Tổng thu,3000',
          'Tiền mặt,1000',
          'QR,2000',
          'Số giao dịch,2',
          '',
          'Thời gian,Mã tham chiếu,Phương thức,Số tiền',
          '2026-12-04 12:30,REF-1,QR,2000',
          '2026-12-04 08:00,REF-0,Tiền mặt,1000',
        ]);
      },
    );

    test(
      'the axis has four equal steps of 1, 2, 2.5 or 5 times a power of ten',
      () {
        expect(axisStep(0), 1);
        expect(axisStep(4000), 1000);
        expect(axisStep(4001), 2000);
        expect(axisStep(835000), 250000);
        expect(axisStep(1000001), 500000);
        expect(axisStep(800000), 200000);
        expect(compactVnd(0), '0');
        expect(compactVnd(900000), '900k');
        expect(compactVnd(1250000), '1.250k');
        expect(compactVnd(1500), '1500');
      },
    );

    test(
      'the busiest bars are the biggest first, the earlier one when equal',
      () async {
        rows = [
          ('Cash', 5000, vn(12, 4, 9)),
          ('Cash', 9000, vn(12, 4, 15)),
          ('QR', 9000, vn(12, 4, 11)),
          ('Cash', 1000, vn(12, 4, 13)),
        ];
        await reports.load();
        expect(reports.busiest(3).map((b) => b.key), ['11', '15', '09']);
        expect(reports.busiest(1).map((b) => b.key), ['11']);
      },
    );

    test(
      'the biggest and smallest transaction, the newest when equal, none for nothing',
      () async {
        await reports.load();
        expect(reports.largest, isNull);
        expect(reports.smallest, isNull);
        rows = [
          ('Cash', 7000, vn(12, 4, 9)),
          ('QR', 7000, vn(12, 4, 12)),
          ('Cash', 2000, vn(12, 4, 10)),
          ('Cash', 2000, vn(12, 4, 14)),
        ];
        await reports.load();
        expect(
          reports.largest!['paidAtUtc'],
          vn(12, 4, 12).toUtc().toIso8601String(),
        );
        expect(
          reports.smallest!['paidAtUtc'],
          vn(12, 4, 14).toUtc().toIso8601String(),
        );
      },
    );

    test('a range with more than 100 transactions is marked partial', () async {
      rows = [('Cash', 10000, vn(12, 4, 9))];
      await reports.load();
      expect(reports.partial, isFalse);
      reports = DesktopReportsController(
        clock: () => DateTime.utc(2026, 12, 4, 10),
        read: (p) async => answer(p, rows, more: 500),
      );
      await reports.load();
      expect(reports.partial, isTrue);
      expect(reports.data!.count, 500);
    });

    test(
      'a failure is explained; a quiet refresh that fails keeps what was shown',
      () async {
        rows = [('Cash', 10000, vn(12, 4, 9))];
        var fail = true;
        final r = DesktopReportsController(
          clock: () => DateTime.utc(2026, 12, 4, 10),
          read: (p) async {
            if (fail) throw const MainBackendException('x', statusCode: 503);
            return answer(p, rows);
          },
        );
        await r.load();
        expect(
          r.error,
          'Hệ thống chưa cung cấp hoặc chưa bật báo cáo khoản thu.',
        );
        expect(r.data, isNull);
        fail = false;
        await r.load();
        expect(r.error, isNull);
        expect(r.data!.total, 10000);
        fail = true;
        await r.load(quiet: true);
        expect(
          r.error,
          isNull,
          reason: 'a quiet refresh does not replace the report with an error',
        );
        expect(r.data!.total, 10000);
        r.dispose();
      },
    );

    test(
      'a quiet read that fails with nothing on screen still says why, so the page is never blank',
      () async {
        final r = DesktopReportsController(
          clock: () => DateTime.utc(2026, 12, 4, 10),
          read: (p) async =>
              throw const AuthenticationException('Tài khoản bị từ chối.'),
        );
        // The cashier's read is overtaken by a quiet refresh (the cashier controller starts one in the background).
        final first = r.load();
        final second = r.load(quiet: true);
        await Future.wait([first, second]);
        expect(r.data, isNull);
        expect(r.loading, isFalse);
        expect(r.error, 'Tài khoản bị từ chối.');
        r.dispose();
      },
    );

    test('an answer that does not match what was asked is not shown', () async {
      final r = DesktopReportsController(
        read: (p) async => throw const FormatException('sai phạm vi'),
      );
      await r.load();
      expect(r.error, 'Dữ liệu báo cáo chưa được xác minh nên không hiển thị.');
      r.dispose();
    });

    test(
      'an expired session is reported to the app, not shown as a failure',
      () async {
        var expired = 0;
        final r = DesktopReportsController(
          onExpired: () => expired++,
          read: (p) async => throw const SessionExpiredException(),
        );
        await r.load();
        expect(expired, 1);
        expect(r.error, isNull);
        r.dispose();
      },
    );

    test(
      'an older answer that arrives late does not replace a newer one',
      () async {
        final slow = Completer<CashierCollections>();
        var calls = 0;
        final r = DesktopReportsController(
          clock: () => DateTime.utc(2026, 12, 4, 10),
          read: (p) {
            calls++;
            return calls == 1
                ? slow.future
                : Future.value(answer(p, [('Cash', 2000, vn(12, 4, 9))]));
          },
        );
        final first = r.load();
        await r.usePreset(ReportPreset.today);
        expect(r.data!.total, 2000);
        slow.complete(answer(r.period, [('Cash', 9000, vn(12, 4, 9))]));
        await first;
        expect(r.data!.total, 2000);
        r.dispose();
      },
    );
  });

  group('the report screen', () {
    Future<void> openReports(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const Key('cashier-tab-reports')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-tab-reports')));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    String text(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    testWidgets(
      'opening it reads today, shows the totals as confirmed collections, and writes nothing',
      (tester) async {
        final api = CashierApi();
        await pumpCashier(tester, api: api);
        api.collectionQueries.clear();
        await openReports(tester);
        // The range itself, then the day before it for the comparison.
        expect(api.collectionQueries, hasLength(2));
        final today = CashierPeriod.today();
        expect(
          api.collectionQueries.first['from'],
          today.from.toIso8601String(),
        );
        expect(api.collectionQueries.first['to'], today.to.toIso8601String());
        expect(
          api.collectionQueries.last['to'],
          today.from.toIso8601String(),
          reason: 'the comparison ends where today starts',
        );
        expect(text(tester, 'page-title'), 'Báo cáo');
        expect(find.text('Tổng thu đã xác nhận'), findsWidgets);
        expect(text(tester, 'report-total'), '75.000đ');
        expect(text(tester, 'report-cash'), '25.000đ');
        expect(text(tester, 'report-qr'), '50.000đ');
        expect(text(tester, 'report-count'), '2');
        expect(find.byKey(const Key('report-other')), findsNothing);
        expect(find.byKey(const Key('report-row-event-0')), findsOneWidget);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('a ready-made range asks the hệ thống for that range', (
      tester,
    ) async {
      final api = CashierApi();
      await pumpCashier(tester, api: api);
      await openReports(tester);
      api.collectionQueries.clear();
      await tester.tap(find.byKey(const Key('report-preset-last7')));
      await settle(tester);
      await tester.pumpAndSettle();
      final q = api.collectionQueries.first;
      expect(
        DateTime.parse(q['to']!).difference(DateTime.parse(q['from']!)).inDays,
        7,
      );
      final before = api.collectionQueries.last;
      expect(
        DateTime.parse(
          before['to']!,
        ).difference(DateTime.parse(before['from']!)).inDays,
        7,
        reason: 'the comparison is as long as the range',
      );
      expect(
        tester
            .widget<ChoiceChip>(find.byKey(const Key('report-preset-last7')))
            .selected,
        isTrue,
      );
    });

    testWidgets(
      'the report has no method filter: the list of it is the history',
      (tester) async {
        await pumpCashier(tester, size: const Size(1600, 1100));
        await openReports(tester);
        expect(find.byKey(const Key('report-method-qr')), findsNothing);
        await tester.tap(find.byKey(const Key('report-all-transactions')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('tx-summary')), findsOneWidget);
      },
    );

    testWidgets('the share of each method is drawn and said in words', (
      tester,
    ) async {
      final api = CashierApi()
        ..collectionRows = [
          ('Cash', 20000, DateTime.now()),
          ('QR', 30000, DateTime.now()),
          ('Transfer', 50000, DateTime.now()),
        ];
      await pumpCashier(tester, api: api);
      await openReports(tester);
      expect(text(tester, 'report-donut-total'), '100k');
      expect(text(tester, 'report-share-cash'), 'Tiền mặt: 20% (20.000đ)');
      expect(text(tester, 'report-share-qr'), 'QR: 30% (30.000đ)');
      expect(text(tester, 'report-share-other'), 'Khác: 50% (50.000đ)');
      expect(text(tester, 'report-other'), '50.000đ');
    });

    testWidgets(
      'the cash card says it counts in the till and the QR card that it does not',
      (tester) async {
        await pumpCashier(tester);
        await openReports(tester);
        expect(find.text('33% • Tính vào két'), findsOneWidget);
        expect(find.text('67% • Không cộng két'), findsOneWidget);
        expect(text(tester, 'report-average'), 'TB: 37.500đ / giao dịch');
      },
    );

    testWidgets('the total says how it moved against the day before', (
      tester,
    ) async {
      final api = CashierApi()
        ..earlierCollectionRows = [('Cash', 50000, DateTime.now())];
      await pumpCashier(tester, api: api);
      await openReports(tester);
      expect(text(tester, 'report-change'), '+50% so với hôm qua');
      api.earlierCollectionRows = [('Cash', 100000, DateTime.now())];
      await tester.tap(find.byKey(const Key('report-refresh')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(text(tester, 'report-change'), '-25% so với hôm qua');
      await tester.tap(find.byKey(const Key('report-preset-last7')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('so với kỳ trước'),
        findsOneWidget,
        reason: 'a longer range is compared with the range before it',
      );
    });

    testWidgets(
      'each bar of the chart is cash under QR, and the axis names the amounts',
      (tester) async {
        final hour = DateTime.now()
            .toUtc()
            .add(const Duration(hours: 7))
            .hour
            .toString()
            .padLeft(2, '0');
        await pumpCashier(tester);
        await openReports(tester);
        final cash = tester.getSize(find.byKey(Key('report-bar-cash-$hour')));
        final qr = tester.getSize(find.byKey(Key('report-bar-qr-$hour')));
        expect(
          qr.height / cash.height,
          closeTo(2, 0.05),
          reason: '50.000đ against 25.000đ',
        );
        final top = tester
            .getTopLeft(find.byKey(Key('report-bar-qr-$hour')))
            .dy;
        final bottom = tester
            .getTopLeft(find.byKey(Key('report-bar-cash-$hour')))
            .dy;
        expect(top, lessThan(bottom), reason: 'QR is stacked on top of cash');
        expect(text(tester, 'report-axis-0'), '0');
        expect(text(tester, 'report-axis-4'), '80k');
      },
    );

    testWidgets('only the five newest transactions are listed here', (
      tester,
    ) async {
      final now = DateTime.now();
      final api = CashierApi()
        ..collectionRows = [
          for (var i = 0; i < 8; i++)
            ('Cash', 10000 + i * 1000, now.add(Duration(seconds: i))),
        ];
      await pumpCashier(tester, api: api);
      await openReports(tester);
      expect(find.byKey(const Key('report-row-event-7')), findsOneWidget);
      expect(find.byKey(const Key('report-row-event-3')), findsOneWidget);
      expect(find.byKey(const Key('report-row-event-2')), findsNothing);
      expect(text(tester, 'report-count'), '8');
    });

    testWidgets(
      'the busiest hour and the biggest and smallest transaction are shown',
      (tester) async {
        final now = DateTime.now().toUtc().add(const Duration(hours: 7));
        final hour = now.hour.toString().padLeft(2, '0');
        final next = ((now.hour + 1) % 24).toString().padLeft(2, '0');
        await pumpCashier(tester, size: const Size(1600, 1100));
        await openReports(tester);
        expect(find.text('Giờ cao điểm'), findsOneWidget);
        expect(find.byKey(Key('report-peak-$hour')), findsOneWidget);
        expect(find.text('$hour:00 – $next:00'), findsOneWidget);
        expect(find.text('2 giao dịch'), findsOneWidget);
        expect(text(tester, 'report-largest'), '50.000đ');
        expect(text(tester, 'report-smallest'), '25.000đ');
        expect(find.byKey(const Key('report-insights-partial')), findsNothing);
      },
    );

    testWidgets(
      'a longer range names the busiest days, and a partial one says so',
      (tester) async {
        final api = CashierApi()
          ..collectionRows = [('QR', 30000, DateTime.now())]
          ..collectionsMore = 240;
        await pumpCashier(tester, api: api, size: const Size(1600, 1100));
        await openReports(tester);
        expect(
          find.byKey(const Key('report-insights-partial')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('report-preset-last7')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.text('Ngày thu nhiều nhất'), findsOneWidget);
        expect(find.text('Giờ cao điểm'), findsNothing);
      },
    );

    testWidgets('a range with nothing collected has no busiest hour', (
      tester,
    ) async {
      await pumpCashier(tester, api: CashierApi()..collectionsEmpty = true);
      await openReports(tester);
      expect(find.byKey(const Key('report-peaks-empty')), findsOneWidget);
      expect(find.byKey(const Key('report-largest')), findsNothing);
    });

    testWidgets(
      'the till shows what the open shift should hold, whatever the range',
      (tester) async {
        final api = CashierApi()..openingCash = 200000;
        await pumpCashier(tester, api: api, size: const Size(1600, 1100));
        await openReports(tester);
        expect(text(tester, 'report-till-expected'), '225.000đ');
        expect(text(tester, 'report-till-opening'), '200.000đ');
        expect(text(tester, 'report-till-cash'), '25.000đ');
        await tester.tap(find.byKey(const Key('report-preset-last30')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(text(tester, 'report-till-expected'), '225.000đ');
      },
    );

    testWidgets(
      'without an open shift the till says so instead of showing a number',
      (tester) async {
        await pumpCashier(
          tester,
          api: CashierApi()..hasOpenShift = false,
          size: const Size(1600, 1100),
        );
        await openReports(tester);
        expect(find.byKey(const Key('report-till-closed')), findsOneWidget);
        expect(find.byKey(const Key('report-till-expected')), findsNothing);
      },
    );

    testWidgets('the copy button puts the report on the clipboard as CSV', (
      tester,
    ) async {
      await pumpCashier(tester);
      final copied = captureClipboard(tester);
      await openReports(tester);
      await tester.tap(find.byKey(const Key('report-export')));
      await tester.pump();
      expect(copied, hasLength(1));
      expect(copied.single, contains('Tổng thu,75000'));
      expect(
        copied.single,
        contains('Thời gian,Mã tham chiếu,Phương thức,Số tiền'),
      );
      expect(find.textContaining('Đã sao chép báo cáo'), findsOneWidget);
    });

    testWidgets('picking dates opens the picker that says the limit', (
      tester,
    ) async {
      await pumpCashier(tester);
      await openReports(tester);
      await tester.tap(find.byKey(const Key('report-range')));
      await tester.pumpAndSettle();
      expect(find.text('Khoản thu chi nhánh · Tối đa 93 ngày'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-range-message')), findsNothing);
    });

    testWidgets('a range with nothing collected says so', (tester) async {
      await pumpCashier(tester, api: CashierApi()..collectionsEmpty = true);
      await openReports(tester);
      expect(find.byKey(const Key('report-empty')), findsOneWidget);
      expect(find.byKey(const Key('report-rows-empty')), findsOneWidget);
      expect(text(tester, 'report-total'), '0đ');
      expect(text(tester, 'report-count'), '0');
    });

    testWidgets(
      'more than 100 transactions: the chart and list say they are partial',
      (tester) async {
        final api = CashierApi()
          ..collectionRows = [('QR', 30000, DateTime.now())]
          ..collectionsMore = 240;
        await pumpCashier(tester, api: api);
        await openReports(tester);
        expect(find.byKey(const Key('report-partial')), findsOneWidget);
        expect(text(tester, 'report-count'), '240');
      },
    );

    testWidgets('a hệ thống without the report explains it and retries', (
      tester,
    ) async {
      final api = CashierApi()..collectionsFail = true;
      await pumpCashier(tester, api: api);
      await openReports(tester);
      expect(
        find.descendant(
          of: find.byKey(const Key('report-error')),
          matching: find.textContaining('chưa cung cấp hoặc chưa bật'),
        ),
        findsOneWidget,
      );
      api.collectionsFail = false;
      await tester.tap(find.text('Thử lại'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-error')), findsNothing);
      expect(text(tester, 'report-total'), '75.000đ');
    });

    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('the report fits at ${entry.key} with text x$scale', (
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
          await openReports(tester);
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('report-total')), findsOneWidget);
          await tester.tap(find.byKey(const Key('report-preset-last30')));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
