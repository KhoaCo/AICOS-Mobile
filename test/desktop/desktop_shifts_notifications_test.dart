import 'package:aicos_mobile/desktop/desktop_shifts_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show setWindow, windowSizes;

Future<void> reveal(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 60 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -120));
    await tester.pump();
  }
  await tester.ensureVisible(target);
  await tester.pump();
}

Future<void> openTab(WidgetTester tester, String tab) async {
  await tester.ensureVisible(find.byKey(Key('cashier-tab-$tab')));
  await tester.pump();
  await tester.tap(find.byKey(Key('cashier-tab-$tab')));
  await settle(tester);
  await tester.pumpAndSettle();
}

/// Opens the Ca thu ngân page on its history tab (the page opens on the current shift).
Future<void> openShifts(WidgetTester tester, {bool history = true}) async {
  await openTab(tester, 'shifts');
  if (!history) return;
  await tester.tap(find.byKey(const Key('shifts-tab-history')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> tapRow(WidgetTester tester, String key) async {
  final row = find.byKey(Key(key));
  await reveal(tester, row);
  await tester.tap(row);
  await settle(tester);
  await tester.pumpAndSettle();
}

CashierApi withShifts() {
  final api = CashierApi()..hasClosedShift = true;
  api.shiftTransactions['shift-1'] = [
    {
      'reference': 'REF-CASH-1',
      'billId': 'bill-s1',
      'method': 'Cash',
      'paidAtUtc': DateTime.now().toUtc().toIso8601String(),
      'amount': 25000,
      'cashierId': 'user-id',
    },
  ];
  return api;
}

String selectable(WidgetTester tester, String key) =>
    tester.widget<SelectableText>(find.byKey(Key(key))).data!;

String shownText(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

Map<String, dynamic> notice(
  String id,
  String kind,
  DateTime at, {
  bool read = false,
}) => {
  'id': id,
  'kind': kind,
  'title': 'Tiêu đề $id',
  'body': 'Nội dung $id',
  'isRead': read,
  'createdAtUtc': at.toUtc().toIso8601String(),
};

void main() {
  group('the notification list logic', () {
    // 5 December 2026, 10:00 in Vietnam.
    final now = DateTime.utc(2026, 12, 5, 3);
    late DesktopNotificationsController n;

    setUp(() async {
      n = DesktopNotificationsController(
        read: () async => {
          'items': [
            notice('old', 'OrderReady', DateTime.utc(2026, 12, 2, 5)),
            notice('today-1', 'OrderReady', DateTime.utc(2026, 12, 5, 1)),
            notice(
              'today-2',
              'TableBillRequested',
              DateTime.utc(2026, 12, 5, 2),
            ),
            notice(
              'yesterday',
              'Other',
              DateTime.utc(2026, 12, 4, 6),
              read: true,
            ),
            // 23:30 in Vietnam on the 4th is 16:30 UTC: still yesterday there.
            notice(
              'late',
              'Other',
              DateTime.utc(2026, 12, 4, 16, 30),
              read: true,
            ),
          ],
        },
      );
      await n.load();
    });
    tearDown(() => n.dispose());

    test(
      'they are grouped by Vietnamese day, the newest day and notification first',
      () {
        final days = n.days(now);
        expect(days.map((d) => d.label), ['Hôm nay', 'Hôm qua', '02/12/2026']);
        expect(days[0].items.map((i) => i['id']), ['today-2', 'today-1']);
        expect(days[1].items.map((i) => i['id']), ['late', 'yesterday']);
      },
    );

    test(
      'a notification just after midnight in Vietnam counts as the new day',
      () {
        expect(
          n.days(DateTime.utc(2026, 12, 4, 17, 30)).first.label,
          'Hôm nay',
          reason: '00:30 on 5 December in Vietnam',
        );
      },
    );

    test('each filter counts and shows what it says', () {
      expect(n.count(NoticeFilter.all), 5);
      expect(n.count(NoticeFilter.unread), 3);
      expect(n.count(NoticeFilter.ready), 2);
      expect(n.count(NoticeFilter.bill), 1);
      expect(
        n.count(NoticeFilter.service),
        2,
        reason: 'a kind it does not name',
      );
      n.setFilter(NoticeFilter.unread);
      expect(n.days(now).expand((d) => d.items).map((i) => i['id']), [
        'today-2',
        'today-1',
        'old',
      ]);
      n.setFilter(NoticeFilter.service);
      expect(n.days(now).expand((d) => d.items).map((i) => i['id']), [
        'late',
        'yesterday',
      ]);
    });
  });

  group('current shift', () {
    testWidgets(
      'the page opens on the shift the cashier has open: four figures, its transactions, its details',
      (tester) async {
        final api = withShifts()..openingCash = 200000;
        await pumpCashier(tester, api: api, size: const Size(1600, 1000));
        await openTab(tester, 'shifts');
        expect(shownText(tester, 'shifts-mine-opening'), '200.000đ');
        expect(shownText(tester, 'shifts-mine-cash'), '25.000đ');
        expect(shownText(tester, 'shifts-mine-expected'), '225.000đ');
        expect(find.byKey(const Key('shifts-mine-qr')), findsOneWidget);
        expect(find.text('1 giao dịch • Vào két'), findsOneWidget);
        expect(find.text('Hiển thị 1–1 / 1 giao dịch'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('shiftcur-titles')),
            matching: find.text('Hóa đơn / Bàn'),
          ),
          findsOneWidget,
        );
        expect(find.text('Bill phiên bàn'), findsOneWidget);
        expect(selectable(tester, 'count-code'), 'CA-TEST');
        expect(selectable(tester, 'count-cashier'), 'Thu ngân thử nghiệm');
        expect(shownText(tester, 'count-expected'), '225.000đ');
        expect(api.writes, isEmpty);
      },
    );

    testWidgets('six transactions to a page', (tester) async {
      final api = withShifts();
      api.shiftTransactions['shift-1'] = [
        for (var i = 0; i < 8; i++)
          {
            'reference': 'REF-$i',
            'eventId': 'ev-$i',
            'method': i.isEven ? 'Cash' : 'QR',
            'paidAtUtc': DateTime.now().toUtc().toIso8601String(),
            'amount': 10000 + i,
            'cashierId': 'user-id',
          },
      ];
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'shifts');
      expect(find.text('Hiển thị 1–6 / 8 giao dịch'), findsOneWidget);
      await tester.tap(find.byKey(const Key('shiftcur-next')));
      await tester.pumpAndSettle();
      expect(find.text('Hiển thị 7–8 / 8 giao dịch'), findsOneWidget);
    });

    testWidgets('a failed transaction read says so and keeps the figures', (
      tester,
    ) async {
      final api = withShifts()..shiftTransactionsFail = true;
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'shifts');
      expect(find.byKey(const Key('shiftcur-error')), findsOneWidget);
      expect(shownText(tester, 'shifts-mine-expected'), isNotEmpty);
    });

    testWidgets(
      'with no open shift the page says so; opening needs payments on',
      (tester) async {
        final api = CashierApi()..hasOpenShift = false;
        await pumpCashier(tester, api: api);
        await openTab(tester, 'shifts');
        expect(shownText(tester, 'shifts-mine'), 'Bạn chưa mở ca');
        expect(find.byKey(const Key('shifts-mine-expected')), findsNothing);
        expect(find.byKey(const Key('shift-disabled')), findsOneWidget);
        expect(find.byKey(const Key('shifts-open')), findsNothing);
        expect(find.byKey(const Key('shifts-count')), findsNothing);
      },
    );

    testWidgets('with no open shift and payments on, "Mở ca" opens one', (
      tester,
    ) async {
      final api = CashierApi()..hasOpenShift = false;
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        size: const Size(1600, 1000),
      );
      await openTab(tester, 'shifts');
      await tester.tap(find.byKey(const Key('shifts-open')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('shift-cash')), '200000');
      await tester.pump();
      await tester.tap(find.byKey(const Key('shift-confirm')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(api.shiftPosts.single.body['openingCash'], 200000);
      expect(selectable(tester, 'count-code'), isNotEmpty);
    });

    testWidgets(
      'the count shows the difference as the cashier types and closes the shift once confirmed',
      (tester) async {
        final api = withShifts();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          size: const Size(1600, 1000),
        );
        await openTab(tester, 'shifts');
        FilledButton confirm() =>
            tester.widget<FilledButton>(find.byKey(const Key('count-confirm')));
        expect(confirm().onPressed, isNull, reason: 'nothing counted yet');
        expect(shownText(tester, 'count-difference'), '—');
        await tester.enterText(find.byKey(const Key('count-cash')), '120000');
        await tester.pump();
        expect(shownText(tester, 'count-difference'), '-5.000đ');
        await tester.enterText(find.byKey(const Key('count-cash')), '125000');
        await tester.pump();
        expect(shownText(tester, 'count-difference'), '0đ');
        await tester.enterText(find.byKey(const Key('count-cash')), '120000');
        await tester.enterText(
          find.byKey(const Key('count-note')),
          'thiếu tiền lẻ',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('count-confirm')));
        await tester.pumpAndSettle();
        // One more question with the amounts; nothing is sent before it is answered.
        expect(api.shiftPosts, isEmpty);
        expect(find.textContaining('chênh lệch -5.000đ'), findsOneWidget);
        await tester.tap(find.byKey(const Key('count-confirm-yes')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(api.shiftPosts, hasLength(1));
        expect(api.shiftPosts.single.path, endsWith('/shift-1/close'));
        expect(api.shiftPosts.single.body['countedCash'], 120000);
        expect(api.shiftPosts.single.body['note'], 'thiếu tiền lẻ');
        expect(api.shiftPosts.single.body['version'], 1);
        expect(shownText(tester, 'shifts-mine'), 'Bạn chưa mở ca');
      },
    );

    testWidgets(
      'backing out of the question closes nothing; an amount above the limit cannot be confirmed',
      (tester) async {
        final api = withShifts();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          size: const Size(1600, 1000),
        );
        await openTab(tester, 'shifts');
        await tester.enterText(find.byKey(const Key('count-cash')), '200000');
        await tester.pump();
        await tester.tap(find.byKey(const Key('count-confirm')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Quay lại'));
        await tester.pumpAndSettle();
        expect(api.shiftPosts, isEmpty);
        await tester.enterText(
          find.byKey(const Key('count-cash')),
          '100000001',
        );
        await tester.pump();
        expect(find.byKey(const Key('count-too-big')), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.byKey(const Key('count-confirm')))
              .onPressed,
          isNull,
        );
      },
    );

    testWidgets('a shift waiting for reconciliation cannot be closed', (
      tester,
    ) async {
      final api = withShifts()..shiftNeedsReview = true;
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        size: const Size(1600, 1000),
      );
      await openTab(tester, 'shifts');
      expect(find.byKey(const Key('shifts-reconcile')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('count-cash')), '200000');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('count-confirm')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('payments off: the count cannot be sent and says why', (
      tester,
    ) async {
      await pumpCashier(
        tester,
        api: withShifts(),
        size: const Size(1600, 1000),
      );
      await openTab(tester, 'shifts');
      expect(find.byKey(const Key('shift-disabled')), findsOneWidget);
      expect(find.byKey(const Key('count-confirm')), findsNothing);
      expect(find.byKey(const Key('shifts-count')), findsNothing);
    });

    testWidgets('"Kiểm đếm & Kết ca" goes to the cash field', (tester) async {
      await pumpCashier(
        tester,
        api: withShifts(),
        payments: true,
        size: const Size(1600, 1000),
      );
      await openTab(tester, 'shifts');
      await tester.tap(find.byKey(const Key('shifts-count')));
      await tester.pump();
      final field = tester.widget<TextField>(
        find.byKey(const Key('count-cash')),
      );
      expect(field.focusNode!.hasFocus, isTrue);
    });

    testWidgets('"Làm mới" reads the shifts again; the tabs switch', (
      tester,
    ) async {
      final api = withShifts();
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'shifts');
      final before = api.reads
          .where((r) => r.contains('cashier-shifts'))
          .length;
      final readsBefore = api.reads
          .where((r) => r.endsWith('/transactions'))
          .length;
      await tester.tap(find.byKey(const Key('shifts-refresh')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(
        api.reads.where((r) => r.contains('cashier-shifts')).length,
        greaterThan(before),
      );
      expect(
        api.reads.where((r) => r.endsWith('/transactions')).length,
        greaterThan(readsBefore),
        reason: 'the transactions of the shift are read again too',
      );
      await tester.tap(find.byKey(const Key('shifts-tab-history')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shifts-titles')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shifts-tab-current')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-titles')), findsOneWidget);
    });
  });

  group('shift history', () {
    testWidgets('open and closed shifts are listed; nothing is written', (
      tester,
    ) async {
      final api = withShifts();
      await pumpCashier(tester, api: api);
      await openShifts(tester);
      expect(find.byKey(const Key('shift-row-CA-TEST')), findsOneWidget);
      expect(find.byKey(const Key('shift-row-CA-OLD')), findsOneWidget);
      expect(find.text('Đang mở'), findsWidgets);
      expect(find.text('Đã kết ca'), findsWidgets);
      expect(api.writes, isEmpty);
    });

    testWidgets('the status filter is sent to the hệ thống', (tester) async {
      final api = withShifts();
      await pumpCashier(tester, api: api);
      await openShifts(tester);
      await tester.tap(find.byKey(const Key('shifts-filter-open')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(api.reads.any((r) => r.contains('status=OPEN')), isTrue);
      await tester.tap(find.byKey(const Key('shifts-filter-closed')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(api.reads.any((r) => r.contains('status=CLOSED')), isTrue);
    });

    testWidgets(
      'the table says how a counted shift ended, and nothing for an open one',
      (tester) async {
        final api = withShifts();
        await pumpCashier(tester, api: api, size: const Size(1600, 1000));
        await openShifts(tester);
        final old = find.byKey(const Key('shift-row-CA-OLD'));
        expect(
          find.descendant(of: old, matching: find.text('Thiếu 5.000đ')),
          findsOneWidget,
        );
        final open = find.byKey(const Key('shift-row-CA-TEST'));
        expect(
          find.descendant(of: open, matching: find.textContaining('Thiếu')),
          findsNothing,
        );
        expect(find.byKey(const Key('shifts-titles')), findsOneWidget);
      },
    );

    testWidgets('the search finds a shift by its code', (tester) async {
      final api = withShifts();
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openShifts(tester);
      await tester.enterText(find.byKey(const Key('shifts-search')), 'old');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shift-row-CA-OLD')), findsOneWidget);
      expect(find.byKey(const Key('shift-row-CA-TEST')), findsNothing);
      await tester.enterText(find.byKey(const Key('shifts-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Không có ca nào khớp.'), findsOneWidget);
    });

    testWidgets('a shift that waits for a payment to be reconciled says so', (
      tester,
    ) async {
      final api = withShifts()..shiftNeedsReview = true;
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openShifts(tester);
      expect(find.text('Cần đối soát'), findsWidgets);
      await tapRow(tester, 'shift-row-CA-TEST');
      expect(find.byKey(const Key('shifts-reconcile')), findsOneWidget);
    });

    testWidgets('no shift yet says so', (tester) async {
      final api = CashierApi()..hasOpenShift = false;
      await pumpCashier(tester, api: api);
      await openShifts(tester);
      expect(find.byKey(const Key('shifts-empty')), findsOneWidget);
    });

    testWidgets(
      'a closed shift shows what was counted, the difference and the transactions',
      (tester) async {
        final api = withShifts();
        api.shiftTransactions['shift-0'] = [
          {
            'reference': 'REF-OLD-1',
            'method': 'Cash',
            'paidAtUtc': DateTime.now().toUtc().toIso8601String(),
            'amount': 40000,
            'cashierId': 'user-id',
            'recovered': true,
          },
        ];
        await pumpCashier(tester, api: api);
        await openShifts(tester);
        await tapRow(tester, 'shift-row-CA-OLD');
        expect(find.text('Ca CA-OLD'), findsOneWidget);
        await reveal(tester, find.textContaining('Chênh lệch (thiếu)'));
        expect(find.textContaining('Chênh lệch (thiếu)'), findsOneWidget);
        await reveal(tester, find.textContaining('Đơn hàng · REF-OLD-1'));
        expect(find.textContaining('Đơn hàng · REF-OLD-1'), findsOneWidget);
        expect(find.textContaining('phục hồi đối soát'), findsOneWidget);
      },
    );

    testWidgets('a table bill transaction is labelled as a session bill', (
      tester,
    ) async {
      final api = withShifts();
      await pumpCashier(tester, api: api);
      await openShifts(tester);
      await tapRow(tester, 'shift-row-CA-TEST');
      await reveal(tester, find.textContaining('Bill phiên bàn · REF-CASH-1'));
      expect(
        find.textContaining('Bill phiên bàn · REF-CASH-1'),
        findsOneWidget,
      );
    });

    testWidgets('a failed transaction read does not hide the shift', (
      tester,
    ) async {
      final api = withShifts()..shiftTransactionsFail = true;
      await pumpCashier(tester, api: api);
      await openShifts(tester);
      await tapRow(tester, 'shift-row-CA-TEST');
      expect(find.text('Ca CA-TEST'), findsOneWidget);
      await reveal(tester, find.byKey(const Key('shifts-transactions-error')));
      expect(
        find.byKey(const Key('shifts-transactions-error')),
        findsOneWidget,
      );
    });
  });

  group('notifications', () {
    List<Map<String, dynamic>> sample() => [
      {
        'id': 'n1',
        'kind': 'TableBillRequested',
        'title': 'Bàn S01 xin tính tiền',
        'body': 'Khách bàn S01 đã bấm xin tính tiền.',
        'isRead': false,
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
      },
      {
        'id': 'n2',
        'kind': 'OrderReady',
        'title': 'Đơn TA-001 sẵn sàng',
        'body': 'Đơn mang về của Minh đã sẵn sàng.',
        'isRead': true,
        'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
      },
    ];

    testWidgets('notifications are listed; selecting one shows it in full', (
      tester,
    ) async {
      final api = CashierApi()..notificationItems.addAll(sample());
      await pumpCashier(tester, api: api);
      await openTab(tester, 'notifications');
      expect(find.text('Bàn S01 xin tính tiền'), findsOneWidget);
      expect(find.byKey(const Key('notification-title')), findsNothing);
      await tester.tap(find.byKey(const Key('notification-n2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-title')), findsOneWidget);
      expect(shownText(tester, 'notification-kind'), 'Món sẵn sàng');
      expect(
        find.descendant(
          of: find.byKey(const Key('notification-state')),
          matching: find.text('Đã đọc'),
        ),
        findsOneWidget,
      );
      expect(shownText(tester, 'notification-body'), contains('của Minh'));
      expect(api.writes, isEmpty);
      expect(
        api.noticeReads,
        isEmpty,
        reason: 'one already read sends nothing',
      );
      await tester.tap(find.byKey(const Key('notification-n1')));
      await tester.pumpAndSettle();
      expect(shownText(tester, 'notification-kind'), 'Xin tính tiền');
      expect(
        find.descendant(
          of: find.byKey(const Key('notification-state')),
          matching: find.text('Đã đọc'),
        ),
        findsOneWidget,
      );
      expect(api.noticeReads, ['n1/read']);
    });

    testWidgets(
      'opening an unread one marks it read and its dot goes for good',
      (tester) async {
        final now = DateTime.now();
        final api = CashierApi()
          ..notificationItems.addAll([
            notice('a', 'OrderReady', now),
            notice('b', 'OrderReady', now),
          ]);
        await pumpCashier(tester, api: api, size: const Size(1600, 1000));
        await openTab(tester, 'notifications');
        expect(find.byKey(const Key('notice-unread-a')), findsOneWidget);
        expect(find.text('Chưa đọc (2)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('notification-a')));
        await tester.pumpAndSettle();
        expect(api.noticeReads, ['a/read']);
        expect(find.byKey(const Key('notice-unread-a')), findsNothing);
        expect(find.byKey(const Key('notice-unread-b')), findsOneWidget);
        expect(find.text('Chưa đọc (1)'), findsOneWidget);
        // Opening it again, or one already read, tells the Backend nothing more.
        await tester.tap(find.byKey(const Key('notification-a')));
        await tester.pumpAndSettle();
        expect(api.noticeReads, ['a/read']);
        // A reload shows what the Backend remembers: still read.
        await tester.tap(find.byKey(const Key('notices-refresh')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('notice-unread-a')), findsNothing);
        expect(find.byKey(const Key('notice-unread-b')), findsOneWidget);
      },
    );

    testWidgets('one button marks every notification read', (tester) async {
      final now = DateTime.now();
      final api = CashierApi()
        ..notificationItems.addAll([
          notice('a', 'OrderReady', now),
          notice('b', 'TableBillRequested', now),
        ]);
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'notifications');
      await tester.tap(find.byKey(const Key('notices-read-all')));
      await tester.pumpAndSettle();
      expect(api.noticeReads, ['read-all']);
      expect(find.byKey(const Key('notice-unread-a')), findsNothing);
      expect(find.byKey(const Key('notice-unread-b')), findsNothing);
      expect(find.text('Chưa đọc (0)'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key('notices-read-all')))
            .onPressed,
        isNull,
        reason: 'nothing left to mark',
      );
    });

    testWidgets('when the Backend refuses, the dot comes back and it says so', (
      tester,
    ) async {
      final api = CashierApi()
        ..notificationItems.add(notice('a', 'OrderReady', DateTime.now()))
        ..noticeReadFails = true;
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'notifications');
      await tester.tap(find.byKey(const Key('notification-a')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notice-unread-a')), findsOneWidget);
      expect(find.textContaining('Chưa đánh dấu đã đọc được'), findsOneWidget);
    });

    testWidgets('the search finds a title or a text, and clears', (
      tester,
    ) async {
      final now = DateTime.now();
      final api = CashierApi()
        ..notificationItems.addAll([
          notice('a', 'OrderReady', now),
          notice('b', 'TableBillRequested', now),
        ]);
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'notifications');
      await tester.enterText(
        find.byKey(const Key('notices-search')),
        'Tiêu đề b',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-b')), findsOneWidget);
      expect(find.byKey(const Key('notification-a')), findsNothing);
      expect(find.text('Hiển thị 1–1 / 1 thông báo'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('notices-search')),
        'nội dung a',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-a')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('notices-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notifications-empty')), findsOneWidget);
      await tester.tap(find.byKey(const Key('notices-search-clear')));
      await tester.pumpAndSettle();
      expect(find.text('Hiển thị 1–2 / 2 thông báo'), findsOneWidget);
    });

    testWidgets('six to a page, newest first, with the page buttons', (
      tester,
    ) async {
      final now = DateTime.now();
      final api = CashierApi()
        ..notificationItems.addAll([
          for (var i = 0; i < 8; i++)
            notice('n$i', 'OrderReady', now.subtract(Duration(minutes: i))),
        ]);
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'notifications');
      expect(find.text('Hiển thị 1–6 / 8 thông báo'), findsOneWidget);
      expect(find.byKey(const Key('notification-n0')), findsOneWidget);
      expect(find.byKey(const Key('notification-n6')), findsNothing);
      await tester.tap(find.byKey(const Key('notices-next')));
      await tester.pumpAndSettle();
      expect(find.text('Hiển thị 7–8 / 8 thông báo'), findsOneWidget);
      expect(find.byKey(const Key('notification-n6')), findsOneWidget);
      expect(find.byKey(const Key('notification-n0')), findsNothing);
      // Narrowing the list goes back to its first page.
      await tester.tap(find.byKey(const Key('notices-filter-bill')));
      await tester.pumpAndSettle();
      expect(find.text('Hiển thị 0 thông báo'), findsOneWidget);
    });

    testWidgets('the chips narrow the list and count what they hold', (
      tester,
    ) async {
      final now = DateTime.now();
      final api = CashierApi()
        ..notificationItems.addAll([
          notice('a', 'OrderReady', now),
          notice('b', 'TableBillRequested', now),
          notice('c', 'OrderReady', now, read: true),
        ]);
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'notifications');
      expect(find.text('Tất cả (3)'), findsOneWidget);
      expect(find.text('Chưa đọc (2)'), findsOneWidget);
      expect(find.text('Món sẵn sàng (2)'), findsOneWidget);
      expect(find.text('Xin tính tiền (1)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('notices-filter-bill')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-b')), findsOneWidget);
      expect(find.byKey(const Key('notification-a')), findsNothing);
      await tester.tap(find.byKey(const Key('notices-filter-unread')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notification-c')), findsNothing);
      expect(find.byKey(const Key('notification-a')), findsOneWidget);
      await tester.tap(find.byKey(const Key('notices-filter-service')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notifications-empty')), findsOneWidget);
      expect(find.text('Không có thông báo nào ở mục này.'), findsOneWidget);
    });

    testWidgets('only unread ones have a dot, and the time says how long ago', (
      tester,
    ) async {
      final now = DateTime.now();
      final api = CashierApi()
        ..notificationItems.addAll([
          notice('a', 'OrderReady', now.subtract(const Duration(minutes: 8))),
          notice(
            'b',
            'OrderReady',
            now.subtract(const Duration(days: 2)),
            read: true,
          ),
        ]);
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'notifications');
      expect(find.byKey(const Key('notice-unread-a')), findsOneWidget);
      expect(find.byKey(const Key('notice-unread-b')), findsNothing);
      expect(shownText(tester, 'notice-time-a'), '8 phút trước');
      // An older one says the day as well as the hour.
      expect(
        shownText(tester, 'notice-time-b'),
        matches(r'^\d\d/\d\d \d\d:\d\d$'),
      );
    });

    testWidgets('a notification offers the page where it is dealt with', (
      tester,
    ) async {
      final now = DateTime.now();
      final api = CashierApi()
        ..notificationItems.addAll([
          notice('a', 'TableBillRequested', now),
          notice('b', 'Other', now),
        ]);
      await pumpCashier(tester, api: api, size: const Size(1600, 1000));
      await openTab(tester, 'notifications');
      await tester.tap(find.byKey(const Key('notification-b')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notice-open')), findsNothing);
      await tester.tap(find.byKey(const Key('notification-a')));
      await tester.pumpAndSettle();
      expect(find.text('Mở Sơ đồ bàn'), findsOneWidget);
      await tester.tap(find.byKey(const Key('notice-open')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('tables-mode-grid')), findsOneWidget);
      expect(find.byKey(const Key('notice-open')), findsNothing);
    });

    testWidgets('no notification says so', (tester) async {
      await pumpCashier(tester);
      await openTab(tester, 'notifications');
      expect(find.byKey(const Key('notifications-empty')), findsOneWidget);
    });

    testWidgets('a failed read shows the error and can be retried', (
      tester,
    ) async {
      final api = CashierApi()..notificationsFail = true;
      await pumpCashier(tester, api: api);
      await openTab(tester, 'notifications');
      expect(find.text('Chưa tải được thông báo'), findsOneWidget);
      api
        ..notificationsFail = false
        ..notificationItems.addAll(sample());
      await tester.tap(find.text('Thử lại'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Bàn S01 xin tính tiền'), findsOneWidget);
    });
  });

  group('sizes and state', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets(
          'shifts and notifications fit at ${entry.key} with text x$scale',
          (tester) async {
            final api = withShifts();
            api.notificationItems.addAll([
              {
                'id': 'n1',
                'kind': 'OrderReady',
                'title': 'Đơn TA-001 sẵn sàng',
                'body': 'Đơn mang về của Minh đã sẵn sàng.',
                'isRead': false,
                'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
              },
            ]);
            await pumpCashier(
              tester,
              api: api,
              size: entry.value,
              textScale: scale,
            );
            await openTab(tester, 'shifts');
            expect(tester.takeException(), isNull);
            await tester.tap(find.byKey(const Key('shifts-tab-history')));
            await settle(tester);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await tapRow(tester, 'shift-row-CA-TEST');
            expect(tester.takeException(), isNull);
            await reveal(tester, find.textContaining('Bill phiên bàn'));
            expect(tester.takeException(), isNull);
            await openTab(tester, 'notifications');
            expect(tester.takeException(), isNull);
            await tapRow(tester, 'notification-n1');
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('resizing keeps the selected shift', (tester) async {
      final api = withShifts();
      await pumpCashier(tester, api: api);
      await openShifts(tester);
      await tapRow(tester, 'shift-row-CA-TEST');
      setWindow(tester, const Size(700, 600));
      await tester.pumpAndSettle();
      expect(find.text('Ca CA-TEST'), findsOneWidget);
      await tester.tap(find.byKey(const Key('shifts-detail-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shift-row-CA-TEST')), findsOneWidget);
    });
  });
}
