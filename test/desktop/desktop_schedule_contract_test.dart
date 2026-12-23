import 'package:aicos_mobile/desktop/desktop_schedule_controller.dart';
import 'package:aicos_mobile/models/work_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_schedule_test.dart' show WorkforceFake, openSchedule;

/// A full-timer has a fixed schedule the manager makes and may sign up for more shifts; a part-timer signs up for shifts. The Backend says
/// which one the employee is.
void main() {
  testWidgets('a part-timer sees the sign-up tab and is told how shifts work', (
    tester,
  ) async {
    await openSchedule(
      tester,
      workforce: WorkforceFake()..contractType = 'PartTime',
    );
    expect(find.byKey(const Key('schedule-tab-register')), findsOneWidget);
    expect(find.byKey(const Key('schedule-contract')), findsOneWidget);
    expect(find.textContaining('Bán thời gian'), findsOneWidget);
  });

  testWidgets(
    'a full-timer sees the manager\'s schedule and can still sign up for shifts',
    (tester) async {
      final fake = await openSchedule(
        tester,
        workforce: WorkforceFake()..contractType = 'FullTime',
      );
      expect(find.byKey(const Key('schedule-tab-register')), findsOneWidget);
      expect(find.byKey(const Key('schedule-tab-mine')), findsOneWidget);
      expect(find.byKey(const Key('schedule-tab-swap')), findsOneWidget);
      expect(find.textContaining('Toàn thời gian'), findsOneWidget);
      // The schedule the manager made is still there to confirm.
      expect(find.byKey(const Key('schedule-cell-a-wait')), findsOneWidget);
      expect(fake.writes(), isEmpty);
    },
  );

  testWidgets('a full-timer with nothing scheduled is offered a sign-up', (
    tester,
  ) async {
    final fake = WorkforceFake()
      ..contractType = 'FullTime'
      ..assignments.clear();
    await openSchedule(tester, workforce: fake);
    expect(find.byKey(const Key('schedule-empty-week')), findsOneWidget);
    expect(find.byKey(const Key('schedule-empty-register')), findsOneWidget);
  });

  testWidgets(
    'a full-timer signs up for a shift of next week and it goes to the manager',
    (tester) async {
      final fake = await openSchedule(
        tester,
        workforce: WorkforceFake()..contractType = 'FullTime',
      );
      await tester.tap(find.byKey(const Key('schedule-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('schedule-tab-register')));
      await tester.pumpAndSettle();
      final day = scheduleDateKey(fake.monday.add(const Duration(days: 7)));
      final cell = find.byKey(Key('schedule-cell-morning-$day'));
      await tester.ensureVisible(cell);
      await tester.tap(cell);
      await tester.pumpAndSettle();
      final send = find.byKey(const Key('schedule-draft-submit'));
      await tester.ensureVisible(send);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(
        fake.requests.where(
          (r) => r.method == 'POST' && r.path.endsWith('/register'),
        ),
        hasLength(1),
      );
    },
  );

  testWidgets('an unknown contract keeps everything open, as before', (
    tester,
  ) async {
    await openSchedule(tester);
    expect(find.byKey(const Key('schedule-tab-register')), findsOneWidget);
    expect(find.byKey(const Key('schedule-contract')), findsNothing);
  });

  test('the kind of contract is read from what the Backend says', () {
    expect(ScheduleContract.parse('FullTime'), ScheduleContract.fullTime);
    expect(ScheduleContract.parse('PartTime'), ScheduleContract.partTime);
    expect(ScheduleContract.parse('Other'), isNull);
    expect(ScheduleContract.parse(null), isNull);
  });
}
