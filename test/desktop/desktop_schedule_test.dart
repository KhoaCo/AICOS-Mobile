import 'dart:convert';

import 'package:aicos_mobile/desktop/desktop_schedule_controller.dart';
import 'package:aicos_mobile/models/work_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'cashier_api_fake.dart';
import 'desktop_shifts_notifications_test.dart' show openTab;

/// The workforce service as the Backend answers it: one employee, one week, a few shifts and two replacement shifts.
class WorkforceFake {
  final requests =
      <
        ({String method, String path, Map<String, String> query, Object? body})
      >[];
  int status = 200;
  final monday = scheduleWeekStart(DateTime.now());
  final assignments = <Map<String, dynamic>>[];
  final replacements = <Map<String, dynamic>>[];

  WorkforceFake() {
    assignments.addAll([
      assignment('a-wait', 0, 'Assigned'),
      assignment('a-ok', 1, 'Confirmed'),
      assignment('a-no', 2, 'Declined'),
    ]);
    replacements.addAll([
      replacement('r-open', 3, mine: null),
      replacement('r-mine', 4, mine: null, assignmentId: 'a-ok'),
      replacement('r-applied', 5, mine: 'Pending'),
    ]);
  }

  String day(int offset) => scheduleDateKey(monday.add(Duration(days: offset)));

  Map<String, dynamic> assignment(String id, int offset, String status) => {
    'id': id,
    'branchId': 'branch-id',
    'employeeId': 'e1',
    'employeeName': 'Linh',
    'workShiftId': 'morning',
    'shiftName': 'Ca Sáng',
    'workDate': day(offset),
    'startTime': '07:00:00',
    'endTime': '12:00:00',
    'status': status,
    'isReplacement': false,
    'checkInAtUtc': null,
    'isAbsent': false,
  };

  Map<String, dynamic> replacement(
    String id,
    int offset, {
    required String? mine,
    String? assignmentId,
  }) => {
    'id': id,
    'branchId': 'branch-id',
    'workDate': day(offset),
    'startTime': '12:00:00',
    'endTime': '17:00:00',
    'shiftName': 'Ca Chiều',
    'originalAssignmentId': assignmentId,
    'originalEmployeeName': 'Nam',
    'reason': 'Bận việc nhà',
    'status': 'Open',
    'applications': mine == null ? 0 : 1,
    'myApplication': mine,
  };

  Future<http.Response?> route(http.Request request) async {
    final path = request.url.path;
    if (!path.startsWith('/api/v1/workforce/')) return null;
    requests.add((
      method: request.method,
      path: path,
      query: request.url.queryParameters,
      body: request.body.isEmpty ? null : jsonDecode(request.body),
    ));
    if (status != 200) return http.Response('{}', status);
    http.Response ok(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    if (request.method == 'GET' && path.endsWith('/work-shifts')) {
      return ok([
        {
          'id': 'morning',
          'branchId': 'branch-id',
          'name': 'Ca Sáng',
          'startTime': '07:00:00',
          'endTime': '12:00:00',
          'hours': 5.0,
          'isActive': true,
        },
      ]);
    }
    if (request.method == 'GET' && path.endsWith('/shift-assignments/mine')) {
      final from = request.url.queryParameters['from']!;
      final to = request.url.queryParameters['to']!;
      return ok([
        for (final a in assignments)
          if (a['workDate'].compareTo(from) >= 0 &&
              a['workDate'].compareTo(to) <= 0)
            a,
      ]);
    }
    if (request.method == 'GET' && path.endsWith('/replacement-shifts')) {
      final from = request.url.queryParameters['from']!;
      final to = request.url.queryParameters['to']!;
      return ok([
        for (final r in replacements)
          if (r['workDate'].compareTo(from) >= 0 &&
              r['workDate'].compareTo(to) <= 0)
            r,
      ]);
    }
    if (request.method == 'POST') return ok(<String, dynamic>{});
    return http.Response('{}', 404);
  }

  List<String> writes() => [
    for (final r in requests)
      if (r.method == 'POST') r.path.replaceFirst('/api/v1/workforce/', ''),
  ];
}

Future<WorkforceFake> openSchedule(
  WidgetTester tester, {
  WorkforceFake? workforce,
}) async {
  final fake = workforce ?? WorkforceFake();
  final api = CashierApi()..extraRoutes = fake.route;
  await pumpCashier(tester, api: api);
  await openTab(tester, 'schedule');
  return fake;
}

void main() {
  testWidgets(
    'the page shows the shifts the manager gave, by status, and the week figures',
    (tester) async {
      await openSchedule(tester);
      expect(find.text('Lịch làm & Đăng ký ca'), findsOneWidget);
      expect(find.byKey(const Key('schedule-cell-a-wait')), findsOneWidget);
      expect(find.text('Chờ xác nhận'), findsWidgets);
      expect(find.text('Đã xác nhận'), findsWidgets);
      expect(find.text('Đã từ chối'), findsWidgets);
      // Confirmed and waiting shifts count, the declined one does not: 2 shifts, 5 + 5 hours.
      expect(
        tester.widget<Text>(find.byKey(const Key('schedule-week-count'))).data,
        '2',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('schedule-week-hours'))).data,
        '10',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('schedule-week-pending')))
            .data,
        '1',
      );
    },
  );

  testWidgets(
    'confirming a shift is sent to the Backend and the answer is read again',
    (tester) async {
      final fake = await openSchedule(tester);
      await tester.tap(find.byKey(const Key('schedule-cell-a-wait')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('schedule-confirm')));
      await tester.pumpAndSettle();
      expect(fake.writes(), ['shift-assignments/a-wait/confirm']);
      expect(find.byKey(const Key('schedule-notice')), findsOneWidget);
    },
  );

  testWidgets('asking to be off a shift needs a reason, and sends it', (
    tester,
  ) async {
    final fake = await openSchedule(tester);
    await tester.tap(find.byKey(const Key('schedule-cell-a-ok')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-decline')));
    await tester.pumpAndSettle();
    final send = find.byKey(const Key('schedule-reason-confirm'));
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('schedule-reason')), 'Ốm');
    await tester.pump();
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(fake.writes(), ['shift-assignments/a-ok/decline']);
    expect(
      fake.requests.last.method,
      'GET',
      reason: 'the schedule is read again after the answer',
    );
    final post = fake.requests.firstWhere((r) => r.method == 'POST');
    expect(post.body, {'reason': 'Ốm'});
  });

  testWidgets('a declined shift offers no action', (tester) async {
    await openSchedule(tester);
    await tester.tap(find.byKey(const Key('schedule-cell-a-no')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-confirm')), findsNothing);
    expect(find.byKey(const Key('schedule-decline')), findsNothing);
  });

  testWidgets(
    'replacement shifts: sign up, withdraw and take back my own request',
    (tester) async {
      final fake = await openSchedule(tester);
      await tester.tap(find.byKey(const Key('schedule-tab-swap')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('schedule-retract-r-mine')), findsOneWidget);
      expect(find.byKey(const Key('schedule-register-r-open')), findsOneWidget);
      expect(
        find.byKey(const Key('schedule-withdraw-r-applied')),
        findsOneWidget,
      );
      // My own request is not offered to me as a shift to take.
      expect(find.byKey(const Key('schedule-register-r-mine')), findsNothing);
      await tester.tap(find.byKey(const Key('schedule-register-r-open')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('schedule-withdraw-r-applied')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('schedule-retract-r-mine')));
      await tester.pumpAndSettle();
      expect(fake.writes(), [
        'replacement-shifts/r-open/register',
        'replacement-shifts/r-applied/withdraw',
        'replacement-shifts/r-mine/retract',
      ]);
    },
  );

  testWidgets(
    'the weekly wish list is not offered: the tab says so and sends nothing',
    (tester) async {
      final fake = await openSchedule(tester);
      final before = fake.requests.length;
      await tester.tap(find.byKey(const Key('schedule-tab-register')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('schedule-register-unavailable')),
        findsOneWidget,
      );
      expect(fake.requests.length, before);
    },
  );

  testWidgets('next week reads the following Monday to Sunday', (tester) async {
    final fake = await openSchedule(tester);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    final next = fake.monday.add(const Duration(days: 7));
    final read = fake.requests.lastWhere(
      (r) => r.path.endsWith('/shift-assignments/mine'),
    );
    expect(read.query['from'], scheduleDateKey(next));
    expect(
      read.query['to'],
      scheduleDateKey(next.add(const Duration(days: 6))),
    );
    expect(find.byKey(const Key('schedule-empty-week')), findsOneWidget);
  });

  testWidgets('an account with no employee profile is told so', (tester) async {
    await openSchedule(tester, workforce: WorkforceFake()..status = 404);
    expect(find.textContaining('chưa có hồ sơ nhân viên'), findsOneWidget);
    expect(find.byKey(const Key('schedule-cell-a-wait')), findsNothing);
  });
}
