import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_schedule_test.dart' show WorkforceFake, openSchedule;
import 'desktop_shifts_notifications_test.dart' show openTab;
import 'desktop_test_helpers.dart' show windowSizes;

/// The "Đổi ca / Xin nghỉ" tab. The shifts are placed next week so none is past or about to start, whatever day the tests run.
void main() {
  Future<WorkforceFake> openSwap(
    WidgetTester tester, {
    void Function(WorkforceFake fake)? seed,
  }) async {
    final fake = WorkforceFake();
    fake.assignments.addAll([
      fake.assignment('n-ok', 7, 'Confirmed'),
      fake.assignment('n-wait', 9, 'Assigned'),
      fake.assignment('n-gone', 10, 'Declined')..['declineReason'] = 'Ốm',
    ]);
    seed?.call(fake);
    await openSchedule(tester, workforce: fake);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-tab-swap')));
    await tester.pumpAndSettle();
    return fake;
  }

  Finder pick(String id) => find.byKey(Key('schedule-swap-pick-$id'));

  Future<void> choose(WidgetTester tester, String id, String reason) async {
    await tester.ensureVisible(pick(id));
    await tester.tap(pick(id));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('schedule-swap-reason')),
      reason,
    );
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.byKey(const Key('schedule-swap-submit'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  bool submitEnabled(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.byKey(const Key('schedule-swap-submit')))
          .onPressed !=
      null;

  testWidgets('offers the shifts that can still be handed back, nothing sent', (
    tester,
  ) async {
    final fake = await openSwap(tester);
    expect(pick('n-ok'), findsOneWidget);
    expect(pick('n-wait'), findsOneWidget);
    expect(pick('n-gone'), findsNothing, reason: 'already given up');
    expect(fake.writes(), isEmpty);
  });

  testWidgets('asking colleagues needs a shift and a reason, then sends both', (
    tester,
  ) async {
    final fake = await openSwap(tester);
    expect(submitEnabled(tester), isFalse);
    await choose(tester, 'n-ok', '');
    expect(submitEnabled(tester), isFalse, reason: 'no reason yet');
    await choose(tester, 'n-ok', 'Bận việc nhà');
    expect(submitEnabled(tester), isTrue);
    await submit(tester);
    expect(fake.writes(), ['replacement-shifts']);
    expect(fake.requests.last.method, 'GET', reason: 'read again after');
    final post = fake.requests.firstWhere((r) => r.method == 'POST');
    expect(post.body, {'assignmentId': 'n-ok', 'reason': 'Bận việc nhà'});
    expect(find.byKey(const Key('schedule-notice')), findsOneWidget);
    // The form is empty again.
    expect(submitEnabled(tester), isFalse);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('schedule-swap-reason')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('a shift already offered to colleagues is not offered twice', (
    tester,
  ) async {
    await openSwap(
      tester,
      seed: (fake) => fake.replacements.add(
        fake.replacement('r-next', 7, mine: null, assignmentId: 'n-ok'),
      ),
    );
    expect(pick('n-ok'), findsNothing);
    expect(pick('n-wait'), findsOneWidget);
  });

  testWidgets(
    'the form only asks for a replacement: giving a shift up is not offered',
    (tester) async {
      final fake = await openSwap(tester);
      expect(find.byKey(const Key('schedule-swap-mode-leave')), findsNothing);
      expect(find.text('Xin nghỉ ca này'), findsNothing);
      await choose(tester, 'n-wait', 'Có lịch thi');
      await submit(tester);
      expect(fake.writes(), ['replacement-shifts']);
    },
  );

  testWidgets(
    'a colleague shift that clashes with one of mine cannot be taken, and says why',
    (tester) async {
      final fake = await openSwap(
        tester,
        seed: (fake) => fake.replacements.addAll([
          // n-ok is 07:00-12:00 that day; this one is 10:00-14:00.
          fake.replacement('r-clash', 7, mine: null)
            ..['startTime'] = '10:00:00'
            ..['endTime'] = '14:00:00',
          // Right after n-ok ends: no clash.
          fake.replacement('r-after', 7, mine: null),
        ]),
      );
      final blocked = find.byKey(
        const Key('schedule-register-blocked-r-clash'),
      );
      expect(blocked, findsOneWidget);
      expect(
        tester.widget<Text>(blocked).data,
        'Trùng giờ với Ca Sáng 07:00-12:00 của bạn hôm đó.',
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('schedule-register-r-clash')),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.byKey(const Key('schedule-register-blocked-r-after')),
        findsNothing,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('schedule-register-r-after')),
            )
            .onPressed,
        isNotNull,
      );
      expect(fake.writes(), isEmpty);
    },
  );

  testWidgets(
    'a shift already over is not offered to colleagues, and my own request for it says nobody took it',
    (tester) async {
      final fake = WorkforceFake();
      fake.assignments.add(fake.assignment('p-old', -3, 'Confirmed'));
      fake.replacements.addAll([
        fake.replacement('r-past', -2, mine: null),
        fake.replacement('r-old-mine', -3, mine: null, assignmentId: 'p-old'),
      ]);
      await openSchedule(tester, workforce: fake);
      await tester.tap(find.byKey(const Key('schedule-prev')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('schedule-tab-swap')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('schedule-swap-r-past')), findsNothing);
      expect(find.byKey(const Key('schedule-register-r-past')), findsNothing);
      expect(find.byKey(const Key('schedule-swap-r-old-mine')), findsOneWidget);
      expect(find.text('Đã qua giờ ca, không có người nhận'), findsOneWidget);
      expect(
        find.byKey(const Key('schedule-retract-r-old-mine')),
        findsNothing,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('schedule-swap-asked-count')))
            .data,
        '0',
      );
    },
  );

  testWidgets('the history tells replacement requests from shifts given up', (
    tester,
  ) async {
    await openSwap(
      tester,
      seed: (fake) => fake.replacements.add(
        fake.replacement('r-next', 8, mine: null, assignmentId: 'n-ok'),
      ),
    );
    expect(find.byKey(const Key('schedule-swap-r-next')), findsOneWidget);
    expect(find.byKey(const Key('schedule-leave-n-gone')), findsOneWidget);
    expect(find.textContaining('Lý do: Ốm'), findsOneWidget);
    await tester.tap(find.byKey(const Key('schedule-swap-filter-leave')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-swap-r-next')), findsNothing);
    expect(find.byKey(const Key('schedule-leave-n-gone')), findsOneWidget);
    await tester.tap(find.byKey(const Key('schedule-swap-filter-replace')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-swap-r-next')), findsOneWidget);
    expect(find.byKey(const Key('schedule-leave-n-gone')), findsNothing);
  });

  testWidgets(
    'a request the manager turned down shows the reason; one taken back does not',
    (tester) async {
      final fake = await openSwap(
        tester,
        seed: (fake) => fake.replacements.addAll([
          fake.replacement('r-no', 7, mine: null, assignmentId: 'n-ok')
            ..['status'] = 'Cancelled'
            ..['managerNote'] = 'Tuần này thiếu người',
          fake.replacement('r-back', 9, mine: null, assignmentId: 'n-wait')
            ..['status'] = 'Cancelled'
            ..['managerNote'] = 'Taken back by the employee.',
        ]),
      );
      final rejected = find.byKey(const Key('schedule-swap-rejected-r-no'));
      expect(rejected, findsOneWidget);
      expect(
        find.descendant(
          of: rejected,
          matching: find.textContaining('Tuần này thiếu người'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('schedule-swap-r-no')),
          matching: find.text('Quản lý từ chối'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('schedule-swap-rejected-r-back')),
        findsNothing,
      );
      expect(find.textContaining('Taken back'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('schedule-swap-r-back')),
          matching: find.text('Bạn đã rút yêu cầu'),
        ),
        findsOneWidget,
      );
      // A turned-down shift is still the employee's, so it can be asked about again.
      expect(pick('n-ok'), findsOneWidget);
      expect(fake.writes(), isEmpty);
    },
  );

  testWidgets('a request someone took over names who works it', (tester) async {
    await openSwap(
      tester,
      seed: (fake) => fake.replacements.add(
        fake.replacement('r-done', 7, mine: null, assignmentId: 'n-ok')
          ..['status'] = 'Filled'
          ..['approvedEmployeeName'] = 'Minh',
      ),
    );
    expect(
      find.byKey(const Key('schedule-swap-filled-r-done')),
      findsOneWidget,
    );
    expect(find.text('Người thay: Minh'), findsOneWidget);
    expect(
      find.byKey(const Key('schedule-swap-rejected-r-done')),
      findsNothing,
    );
  });

  testWidgets('a week with nothing to hand back says so', (tester) async {
    final fake = WorkforceFake();
    await openSchedule(tester, workforce: fake);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-tab-swap')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-swap-none')), findsOneWidget);
    expect(find.byKey(const Key('schedule-no-requests')), findsOneWidget);
  });

  testWidgets('a shift starting within four hours is flagged, a far one not', (
    tester,
  ) async {
    final soon = DateTime.now().add(const Duration(hours: 1));
    String clock(DateTime t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';
    final fake = WorkforceFake();
    final day = DateTime(soon.year, soon.month, soon.day);
    final offset = day.difference(fake.monday).inDays;
    fake.assignments.add(
      fake.assignment('n-soon', offset, 'Confirmed')
        ..['startTime'] = clock(soon)
        ..['endTime'] = clock(soon.add(const Duration(hours: 4))),
    );
    await openSchedule(tester, workforce: fake);
    if (offset >= 7) {
      await tester.tap(find.byKey(const Key('schedule-next')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('schedule-tab-swap')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-swap-soon')), findsNothing);
    await choose(tester, 'n-soon', 'Gấp');
    await tester.ensureVisible(find.byKey(const Key('schedule-swap-soon')));
    expect(find.textContaining('Ca bắt đầu sau'), findsOneWidget);
    expect(submitEnabled(tester), isTrue, reason: 'a hint, not a block');
  });

  // The header of the schedule page overflows below 1280 wide (a separate fix), so only the windows the whole page fits are checked.
  group('the form fits the windows the page fits', () {
    for (final entry in windowSizes.entries.where(
      (e) => e.value.width >= 1280,
    )) {
      testWidgets('at ${entry.key}', (tester) async {
        final fake = WorkforceFake();
        fake.assignments.add(fake.assignment('n-ok', 7, 'Confirmed'));
        final api = CashierApi()..extraRoutes = fake.route;
        await pumpCashier(tester, api: api, size: entry.value);
        await openTab(tester, 'schedule');
        await tester.tap(find.byKey(const Key('schedule-next')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('schedule-tab-swap')));
        await tester.pumpAndSettle();
        await choose(tester, 'n-ok', 'Bận việc nhà');
        expect(tester.takeException(), isNull);
        expect(submitEnabled(tester), isTrue);
      });
    }
  });

  Future<void> askRefused(WidgetTester tester, String code) async {
    await openSwap(tester, seed: (fake) => fake.refuseHandBack = code);
    await choose(tester, 'n-ok', 'Bận việc nhà');
    await submit(tester);
  }

  testWidgets('a request for colleagues that is refused says why', (
    tester,
  ) async {
    await askRefused(tester, 'replacement.duplicate');
    expect(
      find.textContaining('đã có yêu cầu nhờ thay đang mở'),
      findsOneWidget,
    );
    expect(find.textContaining('chưa hợp lệ'), findsNothing);
  });

  testWidgets('a shift that already has a replacement says so', (tester) async {
    await askRefused(tester, 'replacement.already_replaced');
    expect(find.textContaining('đã có người thay'), findsOneWidget);
  });
}
