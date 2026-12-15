import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_schedule_test.dart' show WorkforceFake, openSchedule;

/// The "Lịch làm của tôi" tab at a glance: the card of the next shift, today's column, and what an empty week offers.
void main() {
  String clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  /// A fake with only the shifts given, placed relative to the clock so the tests hold on any day.
  WorkforceFake onlyShifts() => WorkforceFake()..assignments.clear();

  /// A shift of the employee that starts [minutes] from now and lasts three hours.
  Map<String, dynamic> shiftIn(WorkforceFake fake, String id, int minutes) {
    final start = DateTime.now().add(Duration(minutes: minutes));
    final day = DateTime(start.year, start.month, start.day);
    return fake.assignment(id, day.difference(fake.monday).inDays, 'Confirmed')
      ..['startTime'] = clock(start)
      ..['endTime'] = clock(start.add(const Duration(hours: 3)));
  }

  Future<void> openWeekOf(WidgetTester tester, WorkforceFake fake) async {
    await openSchedule(tester, workforce: fake);
    // Late on a Sunday the shift is on the next week; just after midnight on a Monday, one that began before it is on the last.
    final dates = [for (final a in fake.assignments) a['workDate'] as String];
    final String? arrow;
    if (dates.any((d) => d.compareTo(fake.day(7)) >= 0)) {
      arrow = 'schedule-next';
    } else if (dates.any((d) => d.compareTo(fake.day(0)) < 0)) {
      arrow = 'schedule-prev';
    } else {
      arrow = null;
    }
    if (arrow != null) {
      await tester.tap(find.byKey(Key(arrow)));
      await tester.pumpAndSettle();
    }
  }

  String title(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('schedule-selection-title')))
      .data!;

  testWidgets('the card shows the next shift before anything is picked', (
    tester,
  ) async {
    final fake = onlyShifts();
    fake.assignments.addAll([
      shiftIn(fake, 'later', 120),
      shiftIn(fake, 'soon', 90),
    ]);
    await openWeekOf(tester, fake);
    expect(title(tester), 'Ca sắp tới của bạn');
    expect(find.byKey(const Key('schedule-detail')), findsOneWidget);
    expect(find.textContaining('Bắt đầu sau'), findsOneWidget);
    // The earlier of the two, not the first in the list.
    final soonStart = fake.assignments.last['startTime'].toString().substring(
      0,
      5,
    );
    expect(find.textContaining(soonStart), findsWidgets);
  });

  testWidgets(
    'picking a cell shows that shift, and picking it again goes back',
    (tester) async {
      final fake = onlyShifts();
      fake.assignments.addAll([
        shiftIn(fake, 'later', 120),
        shiftIn(fake, 'soon', 90),
      ]);
      await openWeekOf(tester, fake);
      await tester.ensureVisible(find.byKey(const Key('schedule-cell-later')));
      await tester.tap(find.byKey(const Key('schedule-cell-later')));
      await tester.pumpAndSettle();
      expect(title(tester), 'Ca đang chọn');
      expect(find.byKey(const Key('schedule-countdown')), findsNothing);
      await tester.tap(find.byKey(const Key('schedule-cell-later')));
      await tester.pumpAndSettle();
      expect(title(tester), 'Ca sắp tới của bạn');
      expect(find.byKey(const Key('schedule-countdown')), findsOneWidget);
    },
  );

  testWidgets('a shift that is on now says so', (tester) async {
    final fake = onlyShifts();
    fake.assignments.add(shiftIn(fake, 'now', -30));
    await openWeekOf(tester, fake);
    expect(title(tester), 'Ca sắp tới của bạn');
    expect(find.textContaining('Đang diễn ra'), findsOneWidget);
  });

  testWidgets('a week with nothing left says so instead of staying blank', (
    tester,
  ) async {
    final fake = onlyShifts();
    fake.assignments.add(fake.assignment('old', -7, 'Confirmed'));
    await openSchedule(tester, workforce: fake);
    await tester.tap(find.byKey(const Key('schedule-prev')));
    await tester.pumpAndSettle();
    expect(title(tester), 'Ca đang chọn');
    expect(find.byKey(const Key('schedule-no-upcoming')), findsOneWidget);
    expect(find.byKey(const Key('schedule-countdown')), findsNothing);
  });

  testWidgets('an empty week offers to sign up and goes to that tab', (
    tester,
  ) async {
    await openSchedule(tester, workforce: onlyShifts());
    expect(find.byKey(const Key('schedule-empty-week')), findsOneWidget);
    await tester.tap(find.byKey(const Key('schedule-empty-register')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-empty-week')), findsNothing);
    final today = DateTime.now();
    final key =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    expect(find.byKey(Key('schedule-signup-day-$key')), findsOneWidget);
  });

  testWidgets('today is marked in the week grid, other weeks are not', (
    tester,
  ) async {
    await openSchedule(tester, workforce: onlyShifts());
    expect(find.byKey(const Key('schedule-today-label')), findsOneWidget);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-today-label')), findsNothing);
  });
}
