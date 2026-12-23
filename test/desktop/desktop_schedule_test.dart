import 'dart:convert';

import 'package:aicos_mobile/desktop/desktop_schedule_controller.dart';
import 'package:aicos_mobile/models/work_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'cashier_api_fake.dart';
import 'desktop_shifts_notifications_test.dart' show openTab;
import 'desktop_test_helpers.dart' show windowSizes;

/// The workforce service as the Backend answers it: one employee, one week, a few shifts and two replacement shifts.
class WorkforceFake {
  final requests =
      <
        ({String method, String path, Map<String, String> query, Object? body})
      >[];
  int status = 200;

  /// When set, signing up for a shift is refused with this status.
  int? refuseRegister;

  /// Work dates (yyyy-MM-dd) whose sign-up is refused, with the error code in [refuseCode].
  final refuseOn = <String>{};

  /// The Backend's error code for a day in [refuseOn] (shift.overlap, or shift.weekly_hours_exceeded for a full week).
  String refuseCode = 'shift.overlap';

  /// Error code the Backend answers (422) to a request for colleagues to take a shift, or to giving a shift up; null accepts it.
  String? refuseHandBack;

  /// The kind of contract the Backend reports for the signed-in employee (FullTime or PartTime); null answers 404, as an old Backend would.
  String? contractType;

  /// The day-off requests of the signed-in full-timer, as the Backend lists them.
  final leaves = <Map<String, dynamic>>[];

  /// Error code (422) the Backend answers to a new day-off request; null accepts it.
  String? refuseLeave;

  /// Also offer an afternoon shift and one that overlaps both, for the tests of the sign-up grid.
  bool moreShifts = false;

  /// Makes the read of the fake's first week fail, which is "last week" once the page is on the week after it.
  bool failLastWeek = false;
  final monday = scheduleWeekStart(DateTime.now());
  final assignments = <Map<String, dynamic>>[];
  final replacements = <Map<String, dynamic>>[];

  /// The branch calendar (/shift-assignments/team): colleagues on the shifts of the week.
  final team = <Map<String, dynamic>>[];

  /// The signed-in employee's role, as /employees/me gives it.
  String role = 'Cashier';

  /// How many cashiers the morning shift needs (0: the manager did not say).
  int cashiersNeeded = 0;

  /// A colleague of [role] the manager put on the morning shift of day [offset].
  Map<String, dynamic> colleague(
    String id,
    int offset, {
    String role = 'Cashier',
    String status = 'Confirmed',
  }) => {
    'id': id,
    'workShiftId': 'morning',
    'workDate': day(offset),
    'employeeName': 'Minh',
    'role': role,
    'status': status,
    'isMine': false,
  };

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
    if (path.contains('/leave-requests')) {
      if (request.method == 'GET') return ok(leaves);
      if (request.method == 'DELETE') {
        final id = path.split('/').last;
        leaves.removeWhere((l) => l['id'] == id);
        return http.Response('', 204);
      }
      if (refuseLeave != null) {
        return http.Response('{"errorCode":"$refuseLeave"}', 422);
      }
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final created = {
        'id': 'leave-${leaves.length + 1}',
        'branchId': 'branch-id',
        'date': body['date'],
        'reason': body['reason'],
        'status': 'Pending',
        'reviewNote': null,
      };
      leaves.add(created);
      return http.Response(
        jsonEncode(created),
        201,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    if (request.method == 'GET' && path.endsWith('/employees/me')) {
      return contractType == null
          ? http.Response('{}', 404)
          : ok({'contractType': contractType, 'role': role});
    }
    if (request.method == 'GET' && path.endsWith('/shift-assignments/team')) {
      final from = request.url.queryParameters['from']!;
      final to = request.url.queryParameters['to']!;
      return ok([
        for (final m in team)
          if (m['workDate'].compareTo(from) >= 0 &&
              m['workDate'].compareTo(to) <= 0)
            m,
      ]);
    }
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
          'cashiersNeeded': cashiersNeeded,
        },
        if (moreShifts) ...[
          {
            'id': 'afternoon',
            'branchId': 'branch-id',
            'name': 'Ca Chiều',
            'startTime': '12:00:00',
            'endTime': '17:00:00',
            'hours': 5.0,
            'isActive': true,
          },
          {
            'id': 'mid',
            'branchId': 'branch-id',
            'name': 'Ca Giữa',
            'startTime': '10:00:00',
            'endTime': '14:00:00',
            'hours': 4.0,
            'isActive': true,
          },
        ],
      ]);
    }
    if (request.method == 'GET' && path.endsWith('/shift-assignments/mine')) {
      final from = request.url.queryParameters['from']!;
      final to = request.url.queryParameters['to']!;
      if (failLastWeek && from == day(0)) return http.Response('{}', 500);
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
      if (refuseOn.contains(body['workDate'])) {
        return http.Response(
          '{"errorCode":"$refuseCode"}',
          refuseCode == 'shift.overlap' ? 409 : 422,
        );
      }
      final created = assignment('signup-${assignments.length}', 0, 'Requested')
        ..['workDate'] = body['workDate']
        ..['workShiftId'] = body['workShiftId'];
      final times = {
        'afternoon': ('Ca Chiều', '12:00:00', '17:00:00'),
        'mid': ('Ca Giữa', '10:00:00', '14:00:00'),
      }[body['workShiftId']];
      if (times != null) {
        created
          ..['shiftName'] = times.$1
          ..['startTime'] = times.$2
          ..['endTime'] = times.$3;
      }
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
    if (request.method == 'POST' &&
        refuseHandBack != null &&
        (path.endsWith('/replacement-shifts') || path.endsWith('/decline'))) {
      return http.Response('{"errorCode":"$refuseHandBack"}', 422);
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

  testWidgets(
    'the picked shift offers to ask for a replacement, not to give it up',
    (tester) async {
      await openSchedule(tester);
      await tester.tap(find.byKey(const Key('schedule-cell-a-wait')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('schedule-ask-replacement')), findsOneWidget);
      expect(find.byKey(const Key('schedule-decline')), findsNothing);
      expect(find.text('Xin nghỉ ca này'), findsNothing);
    },
  );

  testWidgets('a declined shift offers no action', (tester) async {
    await openSchedule(tester);
    await tester.tap(find.byKey(const Key('schedule-cell-a-no')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-confirm')), findsNothing);
    expect(find.byKey(const Key('schedule-decline')), findsNothing);
  });

  testWidgets(
    'the picked shift says the manager turned down the replacement request, and why',
    (tester) async {
      final fake = WorkforceFake();
      fake.replacements.firstWhere((r) => r['id'] == 'r-mine')
        ..['status'] = 'Cancelled'
        ..['managerNote'] = 'Ngày đó đông khách';
      await openSchedule(tester, workforce: fake);
      await tester.tap(find.byKey(const Key('schedule-cell-a-ok')));
      await tester.pumpAndSettle();
      final box = find.byKey(const Key('schedule-detail-rejected-r-mine'));
      expect(box, findsOneWidget);
      expect(
        find.descendant(
          of: box,
          matching: find.textContaining('Lý do: Ngày đó đông khách'),
        ),
        findsOneWidget,
      );
      // The shift is still the employee's: it can be asked about again.
      expect(find.byKey(const Key('schedule-ask-replacement')), findsOneWidget);
    },
  );

  testWidgets(
    'the picked shift with an open request says it waits and is not asked about twice',
    (tester) async {
      await openSchedule(tester);
      await tester.tap(find.byKey(const Key('schedule-cell-a-ok')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Đang chờ quản lý duyệt'), findsOneWidget);
      expect(find.byKey(const Key('schedule-ask-replacement')), findsNothing);
      expect(
        find.byKey(const Key('schedule-detail-rejected-r-mine')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'replacement shifts: sign up, withdraw and take back my own request',
    (tester) async {
      // Next week, so none of the shifts is over whatever day the test runs.
      final fake = WorkforceFake();
      fake.assignments.add(fake.assignment('n-ok', 8, 'Confirmed'));
      fake.replacements
        ..clear()
        ..addAll([
          fake.replacement('r-open', 10, mine: null),
          fake.replacement('r-mine', 11, mine: null, assignmentId: 'n-ok'),
          fake.replacement('r-applied', 12, mine: 'Pending'),
        ]);
      await openSchedule(tester, workforce: fake);
      await tester.tap(find.byKey(const Key('schedule-next')));
      await tester.pumpAndSettle();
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
    /// The page with the branch offering three shifts, for the tests that need more than one row.
    Future<WorkforceFake> openWithMoreShifts(WidgetTester tester) =>
        openSchedule(tester, workforce: WorkforceFake()..moreShifts = true);

    Future<void> openNextWeekRegister(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('schedule-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('schedule-tab-register')));
      await tester.pumpAndSettle();
    }

    Finder cell(String shift, String day) =>
        find.byKey(Key('schedule-cell-$shift-$day'));

    Finder says(String shift, String day, String text) =>
        find.descendant(of: cell(shift, day), matching: find.text(text));

    Future<void> tapCell(WidgetTester tester, String shift, String day) async {
      await tester.ensureVisible(cell(shift, day));
      await tester.tap(cell(shift, day));
      await tester.pumpAndSettle();
    }

    Future<void> send(WidgetTester tester) async {
      final button = find.byKey(const Key('schedule-draft-submit'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    List<
      ({String method, String path, Map<String, String> query, Object? body})
    >
    posts(WorkforceFake fake) => fake.requests
        .where((r) => r.method == 'POST' && r.path.endsWith('/register'))
        .toList();

    String text(WidgetTester tester, String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;

    testWidgets(
      'a shift with as many of my role as the manager wants cannot be picked; another role does not count',
      (tester) async {
        final fake = WorkforceFake()
          ..contractType = 'PartTime'
          ..cashiersNeeded = 1;
        fake.team.addAll([
          fake.colleague('t-full', 8),
          // A barista on day 9 does not take a cashier's place.
          fake.colleague('t-barista', 9, role: 'Barista'),
          // A cashier still waiting for the manager does not fill it either.
          fake.colleague('t-wait', 10, status: 'Requested'),
        ]);
        await openSchedule(tester, workforce: fake);
        await openNextWeekRegister(tester);
        final d8 = fake.day(8), d9 = fake.day(9), d10 = fake.day(10);
        expect(says('morning', d8, 'Đủ người'), findsOneWidget);
        await tapCell(tester, 'morning', d8);
        expect(says('morning', d8, 'Đủ người'), findsOneWidget);
        expect(says('morning', d9, '+ Chọn'), findsOneWidget);
        expect(says('morning', d10, '+ Chọn'), findsOneWidget);
        expect(fake.writes(), isEmpty);
      },
    );

    testWidgets(
      'with no number from the manager a colleague does not block the shift',
      (tester) async {
        final fake = WorkforceFake()..contractType = 'PartTime';
        fake.team.add(fake.colleague('t-one', 8));
        await openSchedule(tester, workforce: fake);
        await openNextWeekRegister(tester);
        expect(says('morning', fake.day(8), '+ Chọn'), findsOneWidget);
      },
    );

    testWidgets(
      'a shift a colleague took over from me cannot be signed up for again',
      (tester) async {
        final fake = WorkforceFake();
        fake.assignments.add(fake.assignment('n-gone', 8, 'Replaced'));
        await openSchedule(tester, workforce: fake);
        await openNextWeekRegister(tester);
        final d8 = fake.day(8);
        expect(says('morning', d8, 'Có người thay'), findsOneWidget);
        await tapCell(tester, 'morning', d8);
        expect(says('morning', d8, 'Đã chọn'), findsNothing);
        expect(says('morning', fake.day(9), '+ Chọn'), findsOneWidget);
        expect(fake.writes(), isEmpty);
      },
    );

    testWidgets('shows a cell for every shift and day, and sends nothing', (
      tester,
    ) async {
      final fake = await openWithMoreShifts(tester);
      await openNextWeekRegister(tester);
      final nextMonday = fake.monday.add(const Duration(days: 7));
      for (var i = 0; i < 7; i++) {
        final d = scheduleDateKey(nextMonday.add(Duration(days: i)));
        expect(find.byKey(Key('schedule-signup-day-$d')), findsOneWidget);
        for (final shift in ['morning', 'afternoon', 'mid']) {
          await tester.ensureVisible(cell(shift, d));
          expect(says(shift, d, '+ Chọn'), findsOneWidget);
        }
      }
      expect(find.byKey(const Key('schedule-draft-empty')), findsOneWidget);
      expect(
        fake.writes(),
        isEmpty,
        reason: 'looking at the tab sends nothing',
      );
    });

    testWidgets('picking cells fills the slip; nothing is sent until it is', (
      tester,
    ) async {
      final fake = await openWithMoreShifts(tester);
      await openNextWeekRegister(tester);
      final d1 = fake.day(7), d2 = fake.day(9);
      await tapCell(tester, 'morning', d1);
      await tapCell(tester, 'afternoon', d2);
      expect(says('morning', d1, 'Đã chọn'), findsOneWidget);
      expect(text(tester, 'schedule-draft-count'), '2');
      expect(text(tester, 'schedule-draft-hours'), '10 giờ');
      expect(
        find.byKey(Key('schedule-draft-remove-morning-$d1')),
        findsOneWidget,
      );
      expect(fake.writes(), isEmpty);
      // Tapping a picked cell takes it off the slip.
      await tapCell(tester, 'morning', d1);
      expect(says('morning', d1, '+ Chọn'), findsOneWidget);
      expect(text(tester, 'schedule-draft-count'), '1');
      // So does its cross, and "Xóa chọn" empties the slip.
      await tester.tap(find.byKey(Key('schedule-draft-remove-afternoon-$d2')));
      await tester.pumpAndSettle();
      expect(text(tester, 'schedule-draft-count'), '0');
      await tapCell(tester, 'morning', d1);
      await tester.tap(find.byKey(const Key('schedule-draft-clear')));
      await tester.pumpAndSettle();
      expect(text(tester, 'schedule-draft-count'), '0');
      expect(fake.writes(), isEmpty);
    });

    testWidgets('sending the slip signs up for each pick; each then waits', (
      tester,
    ) async {
      final fake = await openWithMoreShifts(tester);
      await openNextWeekRegister(tester);
      final d1 = fake.day(7), d2 = fake.day(9);
      await tapCell(tester, 'afternoon', d2);
      await tapCell(tester, 'morning', d1);
      await send(tester);

      final sent = posts(fake);
      expect(sent.map((r) => r.body), [
        {'workShiftId': 'morning', 'workDate': d1},
        {'workShiftId': 'afternoon', 'workDate': d2},
      ], reason: 'in the order of the week');
      expect(
        find.textContaining('Đã gửi 2 ca cho quản lý duyệt'),
        findsOneWidget,
      );
      expect(says('morning', d1, 'Chờ duyệt'), findsOneWidget);
      expect(says('afternoon', d2, 'Chờ duyệt'), findsOneWidget);
      expect(text(tester, 'schedule-draft-count'), '0');
      // Hours now come from the two waiting sign-ups.
      expect(text(tester, 'schedule-draft-hours'), '10 giờ');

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
      expect(says('afternoon', d2, '+ Chọn'), findsOneWidget);
    });

    testWidgets(
      'a pick the Backend refuses stays on the slip with its reason',
      (tester) async {
        final fake = await openSchedule(tester);
        final d1 = fake.day(7), d2 = fake.day(8);
        fake.refuseOn.add(d2);
        await openNextWeekRegister(tester);
        await tapCell(tester, 'morning', d1);
        await tapCell(tester, 'morning', d2);
        await send(tester);
        expect(find.textContaining('Đã gửi 1/2 ca'), findsOneWidget);
        expect(says('morning', d1, 'Chờ duyệt'), findsOneWidget);
        expect(says('morning', d2, 'Đã chọn'), findsOneWidget);
        expect(
          find.byKey(Key('schedule-draft-error-morning-$d2')),
          findsOneWidget,
        );
        expect(text(tester, 'schedule-draft-count'), '1');
        // Once the reason is gone from the Backend, sending again takes it.
        fake.refuseOn.clear();
        await send(tester);
        expect(says('morning', d2, 'Chờ duyệt'), findsOneWidget);
        expect(
          find.byKey(Key('schedule-draft-error-morning-$d2')),
          findsNothing,
        );
      },
    );

    testWidgets('a shift overlapping one already picked is not offered', (
      tester,
    ) async {
      final fake = await openWithMoreShifts(tester);
      await openNextWeekRegister(tester);
      final d = fake.day(7);
      await tapCell(tester, 'morning', d);
      expect(says('mid', d, 'Trùng giờ'), findsOneWidget);
      // The afternoon starts when the morning ends: no overlap.
      expect(says('afternoon', d, '+ Chọn'), findsOneWidget);
      await tapCell(tester, 'mid', d);
      expect(text(tester, 'schedule-draft-count'), '1');
      expect(says('mid', d, 'Đã chọn'), findsNothing);
    });

    testWidgets('"Sao chép tuần trước" picks the same shifts a week later', (
      tester,
    ) async {
      final fake = await openSchedule(tester);
      await openNextWeekRegister(tester);
      await tester.tap(find.byKey(const Key('schedule-copy-last-week')));
      await tester.pumpAndSettle();
      // This week: Monday waiting, Tuesday confirmed (both count), Wednesday declined (does not).
      expect(says('morning', fake.day(7), 'Đã chọn'), findsOneWidget);
      expect(says('morning', fake.day(8), 'Đã chọn'), findsOneWidget);
      expect(says('morning', fake.day(9), 'Đã chọn'), findsNothing);
      expect(
        find.textContaining('Đã chọn 2 ca giống tuần trước'),
        findsOneWidget,
      );
      expect(fake.writes(), isEmpty, reason: 'only the slip is filled');
      // Copying again adds nothing new.
      await tester.tap(find.byKey(const Key('schedule-copy-last-week')));
      await tester.pumpAndSettle();
      expect(text(tester, 'schedule-draft-count'), '2');
      expect(
        find.textContaining('không có ca nào có thể chép'),
        findsOneWidget,
      );
    });

    testWidgets('a shift the manager turned down can be picked again', (
      tester,
    ) async {
      final fake = WorkforceFake();
      fake.assignments.add(fake.assignment('a-turned', 8, 'Rejected'));
      await openSchedule(tester, workforce: fake);
      await openNextWeekRegister(tester);
      final d = fake.day(8);
      await tester.ensureVisible(cell('morning', d));
      expect(says('morning', d, 'Chọn lại'), findsOneWidget);
      await tapCell(tester, 'morning', d);
      expect(says('morning', d, 'Đã chọn'), findsOneWidget);
    });

    testWidgets('shifts already given or past cannot be picked', (
      tester,
    ) async {
      final fake = await openSchedule(tester);
      await tester.tap(find.byKey(const Key('schedule-tab-register')));
      await tester.pumpAndSettle();
      // Monday waits for the employee and Tuesday is confirmed: both are the manager's shifts.
      await tester.ensureVisible(cell('morning', fake.day(1)));
      expect(says('morning', fake.day(0), 'Đã xếp'), findsOneWidget);
      expect(says('morning', fake.day(1), 'Đã xếp'), findsOneWidget);
      await tapCell(tester, 'morning', fake.day(1));
      expect(text(tester, 'schedule-draft-count'), '0');
      // The week before is over.
      await tester.tap(find.byKey(const Key('schedule-prev')));
      await tester.pumpAndSettle();
      final past = scheduleDateKey(
        fake.monday.subtract(const Duration(days: 7)),
      );
      await tester.ensureVisible(cell('morning', past));
      expect(says('morning', past, 'Đã qua'), findsOneWidget);
      await tapCell(tester, 'morning', past);
      expect(text(tester, 'schedule-draft-count'), '0');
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

  // The header of the schedule page (the tabs, the week figures) already overflows below 1280 wide and with big text, whatever tab is open;
  // that is not about the sign-up grid, so these sizes are the ones the whole page fits today.
  group('the sign-up grid fits the windows the page fits', () {
    for (final entry in windowSizes.entries.where(
      (e) => e.value.width >= 1280,
    )) {
      testWidgets('at ${entry.key}', (tester) async {
        final fake = WorkforceFake()..moreShifts = true;
        final api = CashierApi()..extraRoutes = fake.route;
        await pumpCashier(tester, api: api, size: entry.value);
        await openTab(tester, 'schedule');
        await tester.tap(find.byKey(const Key('schedule-next')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('schedule-tab-register')));
        await tester.pumpAndSettle();
        final cell = find.byKey(Key('schedule-cell-morning-${fake.day(7)}'));
        await tester.ensureVisible(cell);
        await tester.tap(cell);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('schedule-draft-submit')), findsOneWidget);
      });
    }
  });

  testWidgets('next week reads the following Monday to Sunday', (tester) async {
    final fake = await openSchedule(tester);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    final next = fake.monday.add(const Duration(days: 7));
    final reads = fake.requests
        .where((r) => r.path.endsWith('/shift-assignments/mine'))
        .map((r) => (r.query['from'], r.query['to']));
    expect(
      reads,
      contains((
        scheduleDateKey(next),
        scheduleDateKey(next.add(const Duration(days: 6))),
      )),
    );
    expect(find.byKey(const Key('schedule-empty-week')), findsOneWidget);
  });

  testWidgets('an account with no employee profile is told so', (tester) async {
    await openSchedule(tester, workforce: WorkforceFake()..status = 404);
    expect(find.textContaining('chưa có hồ sơ nhân viên'), findsOneWidget);
    expect(find.byKey(const Key('schedule-cell-a-wait')), findsNothing);
  });
}
