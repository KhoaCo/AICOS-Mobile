import 'package:aicos_mobile/models/work_schedule.dart';
import 'package:aicos_mobile/widgets/desktop/schedule_format.dart'
    show scheduleDm;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_schedule_test.dart' show WorkforceFake, openSchedule;

/// A full-timer asks the manager for a whole day off; the manager approves it (a paid leave day) or rejects it.
void main() {
  Map<String, dynamic> leave(String id, String status, {String? note}) => {
    'id': id,
    'branchId': 'branch-id',
    'date': scheduleDateKey(DateTime.now().add(const Duration(days: 3))),
    'reason': 'Việc gia đình',
    'status': status,
    'reviewNote': note,
  };

  Future<WorkforceFake> openSwap(
    WidgetTester tester,
    WorkforceFake fake,
  ) async {
    await openSchedule(tester, workforce: fake);
    await tester.tap(find.byKey(const Key('schedule-tab-swap')));
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('a part-timer has no day-off card', (tester) async {
    await openSwap(tester, WorkforceFake()..contractType = 'PartTime');
    expect(find.byKey(const Key('schedule-leave-card')), findsNothing);
  });

  testWidgets('a full-timer picks a day, says why and sends the request', (
    tester,
  ) async {
    final fake = await openSwap(
      tester,
      WorkforceFake()..contractType = 'FullTime',
    );
    expect(find.byKey(const Key('schedule-leave-card')), findsOneWidget);
    // Nothing can be sent before a day and a reason are given.
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('schedule-leave-send')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('schedule-leave-day')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Hôm nay').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('schedule-leave-reason')),
      'Khám bệnh',
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('schedule-leave-send')));
    await tester.tap(find.byKey(const Key('schedule-leave-send')));
    await tester.pumpAndSettle();

    expect(fake.writes(), ['leave-requests']);
    expect(fake.leaves.single['reason'], 'Khám bệnh');
    expect(find.text('Chờ quản lý duyệt'), findsOneWidget);
    expect(find.byKey(const Key('schedule-notice')), findsOneWidget);
  });

  testWidgets(
    'requests show the manager\'s answer and a waiting one can be withdrawn',
    (tester) async {
      final fake = WorkforceFake()
        ..contractType = 'FullTime'
        ..leaves.addAll([
          leave('l-wait', 'Pending'),
          leave('l-no', 'Rejected', note: 'Cuối tuần thiếu người'),
          leave('l-yes', 'Approved'),
        ]);
      await openSwap(tester, fake);
      await tester.ensureVisible(find.byKey(const Key('schedule-leave-l-yes')));
      expect(find.text('Đã duyệt · nghỉ có lương'), findsOneWidget);
      expect(find.text('Quản lý từ chối'), findsOneWidget);
      expect(find.byKey(const Key('schedule-leave-note-l-no')), findsOneWidget);
      // Only the waiting request can be taken back.
      expect(
        find.byKey(const Key('schedule-leave-withdraw-l-no')),
        findsNothing,
      );
      await tester.ensureVisible(
        find.byKey(const Key('schedule-leave-withdraw-l-wait')),
      );
      await tester.tap(find.byKey(const Key('schedule-leave-withdraw-l-wait')));
      await tester.pumpAndSettle();
      expect(fake.writes(), ['leave-requests/l-wait']);
      expect(fake.leaves.map((l) => l['id']), isNot(contains('l-wait')));
    },
  );

  testWidgets('a day already asked for is not offered again', (tester) async {
    final fake = WorkforceFake()
      ..contractType = 'FullTime'
      ..leaves.add(leave('l-wait', 'Pending'));
    await openSwap(tester, fake);
    final asked = scheduleDm(DateTime.now().add(const Duration(days: 3)));
    await tester.tap(find.byKey(const Key('schedule-leave-day')));
    await tester.pumpAndSettle();
    final items = find.byType(DropdownMenuItem<DateTime>);
    expect(
      find.descendant(of: items, matching: find.textContaining('Hôm nay')),
      findsWidgets,
    );
    expect(
      find.descendant(of: items, matching: find.textContaining(asked)),
      findsNothing,
    );
  });
}
