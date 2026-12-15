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

  /// When set, signing up for a shift is refused with this status.
  int? refuseRegister;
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
    if (request.method == 'POST' &&
        path.endsWith('/shift-assignments/register')) {
      if (refuseRegister != null) {
        return http.Response('{"errorCode":"shift.overlap"}', refuseRegister!);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final created = assignment('signup-${assignments.length}', 0, 'Requested')
        ..['workDate'] = body['workDate']
        ..['workShiftId'] = body['workShiftId'];
      assignments.add(created);
      return http.Response(
        jsonEncode(created),
        201,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'DELETE' && path.endsWith('/registration')) {
      final id = path.split('/').reversed.elementAt(1);
      assignments.removeWhere((a) => a['id'] == id);
      return http.Response('', 204);
    }
    if (request.method == 'POST') return ok(<String, dynamic>{});
    return http.Response('{}', 404);
  }

  List<String> writes() => [
    for (final r in requests)
      if (r.method != 'GET') r.path.replaceFirst('/api/v1/workforce/', ''),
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
      await tester.ensureVisible(
        find.byKey(const Key('schedule-register-r-open')),
      );
      await tester.tap(find.byKey(const Key('schedule-register-r-open')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('schedule-withdraw-r-applied')),
      );
      await tester.tap(find.byKey(const Key('schedule-withdraw-r-applied')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('schedule-retract-r-mine')),
      );
      await tester.tap(find.byKey(const Key('schedule-retract-r-mine')));
      await tester.pumpAndSettle();
      expect(fake.writes(), [
        'replacement-shifts/r-open/register',
        'replacement-shifts/r-applied/withdraw',
        'replacement-shifts/r-mine/retract',
      ]);
    },
  );

  group('signing up for a shift', () {
    Future<void> openNextWeekRegister(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('schedule-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('schedule-tab-register')));
      await tester.pumpAndSettle();
    }

    testWidgets('lists every day of the week with a button for the shift', (
      tester,
    ) async {
      final fake = await openSchedule(tester);
      await openNextWeekRegister(tester);
      final nextMonday = fake.monday.add(const Duration(days: 7));
      for (var i = 0; i < 7; i++) {
        final d = scheduleDateKey(nextMonday.add(Duration(days: i)));
        final button = find.byKey(Key('schedule-signup-morning-$d'));
        await tester.dragUntilVisible(
          button,
          find.byType(ListView).last,
          const Offset(0, -150),
        );
        expect(find.byKey(Key('schedule-signup-day-$d')), findsOneWidget);
        expect(button, findsOneWidget);
      }
      expect(
        fake.requests.where((r) => r.method != 'GET'),
        isEmpty,
        reason: 'looking at the tab sends nothing',
      );
    });

    testWidgets('signs up once, then waits for the manager and can withdraw', (
      tester,
    ) async {
      final fake = await openSchedule(tester);
      await openNextWeekRegister(tester);
      final d = fake.day(7);
      final button = find.byKey(Key('schedule-signup-morning-$d'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      final posts = fake.requests
          .where((r) => r.method == 'POST' && r.path.endsWith('/register'))
          .toList();
      expect(posts, hasLength(1));
      expect(posts.single.body, {'workShiftId': 'morning', 'workDate': d});
      expect(find.byKey(Key('schedule-signup-morning-$d')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(Key('schedule-signup-status-morning-$d')),
          matching: find.text('Chờ quản lý duyệt'),
        ),
        findsNothing,
        reason: 'the key is the status text itself',
      );
      expect(
        tester
            .widget<Text>(find.byKey(Key('schedule-signup-status-morning-$d')))
            .data,
        'Chờ quản lý duyệt',
      );
      expect(find.textContaining('Đang chờ quản lý duyệt'), findsOneWidget);

      final id = fake.assignments.last['id'];
      await tester.ensureVisible(find.byKey(Key('schedule-withdraw-$id')));
      await tester.tap(find.byKey(Key('schedule-withdraw-$id')));
      await tester.pumpAndSettle();
      expect(
        fake.requests.any(
          (r) =>
              r.method == 'DELETE' &&
              r.path == '/api/v1/workforce/shift-assignments/$id/registration',
        ),
        isTrue,
      );
      expect(find.byKey(Key('schedule-signup-morning-$d')), findsOneWidget);
    });

    testWidgets('a refused sign-up says so and leaves the shift open', (
      tester,
    ) async {
      final fake = await openSchedule(tester)
        ..refuseRegister = 409;
      await openNextWeekRegister(tester);
      final d = fake.day(7);
      final button = find.byKey(Key('schedule-signup-morning-$d'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Đang chờ quản lý duyệt'), findsNothing);
      expect(find.byKey(const Key('schedule-notice')), findsOneWidget);
      expect(find.byKey(Key('schedule-signup-morning-$d')), findsOneWidget);
      expect(
        fake.assignments.where((a) => a['status'] == 'Requested'),
        isEmpty,
      );
    });

    testWidgets('a shift the manager turned down can be asked for again', (
      tester,
    ) async {
      final fake = WorkforceFake();
      fake.assignments.add(fake.assignment('a-turned', 8, 'Rejected'));
      await openSchedule(tester, workforce: fake);
      await openNextWeekRegister(tester);
      final d = fake.day(8);
      final button = find.byKey(Key('schedule-signup-morning-$d'));
      await tester.ensureVisible(button);
      expect(button, findsOneWidget);
      expect(find.text('Lần trước quản lý không duyệt'), findsOneWidget);
    });

    testWidgets('a shift already given is shown as given, not offered again', (
      tester,
    ) async {
      final fake = await openSchedule(tester);
      await tester.tap(find.byKey(const Key('schedule-tab-register')));
      await tester.pumpAndSettle();
      final d = fake.day(1);
      await tester.ensureVisible(
        find.byKey(Key('schedule-signup-status-morning-$d')),
      );
      expect(find.byKey(Key('schedule-signup-morning-$d')), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(Key('schedule-signup-status-morning-$d')))
            .data,
        'Đã xác nhận',
      );
    });

    testWidgets('a waiting sign-up can be withdrawn from the week page', (
      tester,
    ) async {
      final fake = WorkforceFake();
      fake.assignments.add(fake.assignment('a-asked', 5, 'Requested'));
      await openSchedule(tester, workforce: fake);
      await tester.tap(find.byKey(const Key('schedule-cell-a-asked')));
      await tester.pumpAndSettle();
      expect(find.text('Chờ quản lý duyệt'), findsWidgets);
      await tester.ensureVisible(
        find.byKey(const Key('schedule-withdraw-registration')),
      );
      await tester.tap(find.byKey(const Key('schedule-withdraw-registration')));
      await tester.pumpAndSettle();
      expect(
        fake.requests.any(
          (r) =>
              r.method == 'DELETE' &&
              r.path.endsWith('/shift-assignments/a-asked/registration'),
        ),
        isTrue,
      );
      expect(find.byKey(const Key('schedule-cell-a-asked')), findsNothing);
    });
  });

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
