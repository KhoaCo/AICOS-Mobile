import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_schedule_test.dart' show WorkforceFake, openSchedule;

/// The sign-up grid beyond its cells: the counts above it, "choose the whole week" for a shift, and the hours under each day.
void main() {
  Future<WorkforceFake> openNextWeek(WidgetTester tester) async {
    final fake = await openSchedule(tester);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-tab-register')));
    await tester.pumpAndSettle();
    return fake;
  }

  String text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  /// The words of one pill of the strip above the grid.
  String pill(WidgetTester tester, String key) => tester
      .widget<Text>(
        find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)),
      )
      .data!;
  String dayKey(WorkforceFake fake, int offset) {
    final d = fake.monday.add(Duration(days: offset));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  testWidgets(
    'the strip counts what the week holds, waits for and has picked',
    (tester) async {
      final fake = await openSchedule(tester);
      await tester.tap(find.byKey(const Key('schedule-tab-register')));
      await tester.pumpAndSettle();
      bool says(String key, String count) =>
          pill(tester, key).endsWith('· $count ca');
      final given = fake.assignments
          .where((a) => a['status'] == 'Assigned' || a['status'] == 'Confirmed')
          .where((a) => a['workDate'].compareTo(dayKey(fake, 7)) < 0)
          .length;
      final waiting = fake.assignments
          .where((a) => a['status'] == 'Requested')
          .where((a) => a['workDate'].compareTo(dayKey(fake, 7)) < 0)
          .length;
      expect(says('schedule-strip-given', '$given'), isTrue);
      expect(says('schedule-strip-waiting', '$waiting'), isTrue);
      expect(says('schedule-strip-picked', '0'), isTrue);
    },
  );

  testWidgets(
    '"Chọn cả tuần" picks the whole row and a second tap takes it off',
    (tester) async {
      final fake = await openNextWeek(tester);
      await tester.tap(find.byKey(const Key('schedule-row-morning')));
      await tester.pumpAndSettle();
      expect(text(tester, 'schedule-draft-count'), '7');
      expect(pill(tester, 'schedule-strip-picked'), endsWith('· 7 ca'));
      expect(find.text('Bỏ cả hàng'), findsOneWidget);
      expect(fake.writes(), isEmpty, reason: 'only the slip is filled');
      await tester.tap(find.byKey(const Key('schedule-row-morning')));
      await tester.pumpAndSettle();
      expect(text(tester, 'schedule-draft-count'), '0');
      expect(find.text('Chọn cả tuần'), findsOneWidget);
    },
  );

  testWidgets('a row with one day picked is completed, not cleared', (
    tester,
  ) async {
    final fake = await openNextWeek(tester);
    await tester.tap(
      find.byKey(Key('schedule-cell-morning-${dayKey(fake, 8)}')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-row-morning')));
    await tester.pumpAndSettle();
    expect(text(tester, 'schedule-draft-count'), '7');
  });

  testWidgets('the hours under a day follow the picks', (tester) async {
    final fake = await openNextWeek(tester);
    final hours = 'schedule-day-hours-${dayKey(fake, 9)}';
    expect(text(tester, hours), '—');
    await tester.tap(
      find.byKey(Key('schedule-cell-morning-${dayKey(fake, 9)}')),
    );
    await tester.pumpAndSettle();
    expect(text(tester, hours), contains('giờ'));
  });
}
