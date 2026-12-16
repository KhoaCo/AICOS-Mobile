import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_schedule_test.dart' show WorkforceFake, openSchedule;

/// The sign-up slip before anything is picked: what the week holds, what last week held, and the button to repeat it.
void main() {
  Future<void> openRegister(
    WidgetTester tester, {
    bool nextWeek = false,
  }) async {
    if (nextWeek) {
      await tester.tap(find.byKey(const Key('schedule-next')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('schedule-tab-register')));
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  testWidgets('says what last week held and offers to pick it again', (
    tester,
  ) async {
    await openSchedule(tester);
    await openRegister(tester, nextWeek: true);
    // The week on screen is the one after the fake's week, which has two shifts that count or wait (5 hours each).
    expect(text(tester, 'schedule-slip-last-week'), contains('2 ca'));
    expect(text(tester, 'schedule-slip-last-week'), contains('10 giờ'));
    expect(find.byKey(const Key('schedule-slip-copy')), findsOneWidget);
  });

  testWidgets('the button picks the same shifts and the hint goes away', (
    tester,
  ) async {
    final fake = await openSchedule(tester);
    await openRegister(tester, nextWeek: true);
    await tester.tap(find.byKey(const Key('schedule-slip-copy')));
    await tester.pumpAndSettle();
    expect(text(tester, 'schedule-draft-count'), '2');
    expect(find.byKey(const Key('schedule-slip-copy')), findsNothing);
    expect(fake.writes(), isEmpty, reason: 'only the slip is filled');
  });

  testWidgets('a week after an empty one says there is nothing to repeat', (
    tester,
  ) async {
    await openSchedule(tester);
    await openRegister(tester, nextWeek: true);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    expect(
      text(tester, 'schedule-slip-last-week'),
      contains('không có ca nào'),
    );
    expect(find.byKey(const Key('schedule-slip-copy')), findsNothing);
  });

  testWidgets('says what the week on screen already holds', (tester) async {
    await openSchedule(tester);
    await openRegister(tester);
    expect(
      text(tester, 'schedule-slip-this-week'),
      contains('Tuần này bạn đã có'),
    );
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-slip-this-week')), findsNothing);
  });

  testWidgets('last week unreadable leaves the slip usable', (tester) async {
    final fake = WorkforceFake();
    await openSchedule(tester, workforce: fake);
    fake.failLastWeek = true;
    await openRegister(tester, nextWeek: true);
    expect(find.byKey(const Key('schedule-draft-empty')), findsOneWidget);
    expect(find.byKey(const Key('schedule-slip-copy')), findsNothing);
    expect(find.byKey(const Key('schedule-draft-submit')), findsOneWidget);
  });
}
