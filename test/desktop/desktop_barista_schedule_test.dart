import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import '../main_identity_repository_test.dart' show repository;
import 'desktop_main_kds_test.dart' show KitchenApi;
import 'desktop_schedule_test.dart' show WorkforceFake;
import 'desktop_test_helpers.dart' show setWindow, windowSizes;

/// The Barista workspace has the employee's schedule and shift sign-ups too, the same pages the Cashier has.
void main() {
  Future<WorkforceFake> pumpBarista(
    WidgetTester tester, {
    Size size = const Size(1366, 768),
    double textScale = 1.0,
  }) async {
    setWindow(tester, size, textScale: textScale);
    final kitchen = KitchenApi();
    final work = WorkforceFake();
    final session = DesktopSession(
      MainDesktopAuth(
        repository(
          MockClient((request) async {
            return await work.route(request) ?? await kitchen.handle(request);
          }),
        ),
        tenantCode: 't',
      ),
    );
    addTearDown(session.dispose);
    await session.loadBranches();
    expect(
      await session.signIn(account: 'a', password: 'b', branchId: 'branch-id'),
      isTrue,
    );
    await tester.pumpWidget(DesktopApp(session: session));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    return work;
  }

  Future<void> openSchedule(WidgetTester tester) async {
    final chip = find.byKey(const Key('barista-section-schedule'));
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  testWidgets('the tickets come first and the schedule is not read yet', (
    tester,
  ) async {
    final work = await pumpBarista(tester);
    expect(find.byKey(const Key('kds-ticket-BAR-001')), findsOneWidget);
    expect(find.byKey(const Key('barista-section-schedule')), findsOneWidget);
    expect(
      work.requests,
      isEmpty,
      reason: 'nothing is read until it is opened',
    );
  });

  testWidgets('opening the schedule reads the week and shows it', (
    tester,
  ) async {
    final work = await pumpBarista(tester);
    await openSchedule(tester);
    expect(find.byKey(const Key('schedule-week')), findsOneWidget);
    expect(find.byKey(const Key('kds-ticket-BAR-001')), findsNothing);
    expect(
      work.requests.any((r) => r.path.endsWith('/shift-assignments/mine')),
      isTrue,
    );
  });

  testWidgets('a Barista signs up for a shift and the manager gets it', (
    tester,
  ) async {
    final work = await pumpBarista(tester);
    await openSchedule(tester);
    await tester.tap(find.byKey(const Key('schedule-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-tab-register')));
    await tester.pumpAndSettle();
    final cell = find.byKey(Key('schedule-cell-morning-${work.day(7)}'));
    await tester.tap(cell);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-draft-submit')));
    await tester.pumpAndSettle();
    expect(work.writes(), ['shift-assignments/register']);
  });

  testWidgets('going back to the tickets and again keeps both working', (
    tester,
  ) async {
    await pumpBarista(tester);
    await openSchedule(tester);
    await tester.tap(find.byKey(const Key('barista-section-tickets')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('kds-ticket-BAR-001')), findsOneWidget);
    await openSchedule(tester);
    expect(find.byKey(const Key('schedule-week')), findsOneWidget);
  });

  testWidgets('a resize does not send the employee back to the tickets', (
    tester,
  ) async {
    await pumpBarista(tester);
    await openSchedule(tester);
    setWindow(tester, const Size(900, 700));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-week')), findsOneWidget);
    setWindow(tester, const Size(1600, 900));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('schedule-week')), findsOneWidget);
  });

  testWidgets('a wide window lists the parts in the sidebar under Pha chế', (
    tester,
  ) async {
    await pumpBarista(tester);
    final item = tester.getTopLeft(
      find.byKey(const Key('barista-section-schedule')),
    );
    final workspace = tester.getTopLeft(
      find.byKey(const Key('desktop-nav-barista')),
    );
    expect(item.dx, lessThan(260), reason: 'inside the sidebar');
    expect(item.dy, greaterThan(workspace.dy), reason: 'below the workspace');
    await openSchedule(tester);
    expect(find.byKey(const Key('schedule-week')), findsOneWidget);
  });

  testWidgets('a narrow window keeps the parts as chips above the content', (
    tester,
  ) async {
    await pumpBarista(tester, size: const Size(640, 480));
    final chip = tester.getTopLeft(
      find.byKey(const Key('barista-section-schedule')),
    );
    expect(chip.dy, lessThan(120), reason: 'a chip at the top of the page');
    await openSchedule(tester);
    expect(find.byKey(const Key('schedule-week')), findsOneWidget);
  });

  group('the schedule fits every window, with normal and big text', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('at ${entry.key} with text x$scale', (tester) async {
          await pumpBarista(tester, size: entry.value, textScale: scale);
          await openSchedule(tester);
          expect(tester.takeException(), isNull, reason: 'the week page');
          for (final tab in ['register', 'swap', 'mine']) {
            await tester.tap(find.byKey(Key('schedule-tab-$tab')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'the $tab tab');
          }
        });
      }
    }
  });
}
