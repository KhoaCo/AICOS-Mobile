import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_schedule_test.dart' show WorkforceFake;
import 'desktop_shifts_notifications_test.dart' show openTab;
import 'desktop_test_helpers.dart' show windowSizes;

void main() {
  group('the schedule page fits every window, with normal and big text', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('at ${entry.key} with text x$scale', (tester) async {
          final fake = WorkforceFake();
          final api = CashierApi()..extraRoutes = fake.route;
          await pumpCashier(
            tester,
            api: api,
            size: entry.value,
            textScale: scale,
          );
          await openTab(tester, 'schedule');
          await tester.pumpAndSettle();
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
