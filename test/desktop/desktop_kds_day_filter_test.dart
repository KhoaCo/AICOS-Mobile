import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/desktop/kds_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A kitchen whose tickets are made at the given times: some today, one yesterday evening, one a week and a half old.
Future<DesktopKdsController> _start({DateTime? now}) async {
  final clock = now ?? DateTime(2026, 12, 20, 14, 30);
  final kitchen = DemoKitchen(now: () => clock);
  void add(String code, int minutesAgo) => kitchen.addOrder(
    orderCode: code,
    tableCode: 'A1',
    items: const [(name: 'Americano', quantity: 1, note: null)],
    minutesAgo: minutesAgo,
  );
  add('ORD-TODAY', 30);
  add('ORD-YESTERDAY', 60 * 20);
  add('ORD-OLD', 60 * 24 * 9);
  final controller = DesktopKdsController(
    source: DemoKdsSource(kitchen),
    actorName: 'Barista',
    now: () => clock,
  );
  await controller.load();
  return controller;
}

List<String> _codes(DesktopKdsController c) => [
  for (final col in KdsColumn.values)
    for (final t in c.inColumn(col)) t.ticket.code,
];

void main() {
  test('the board opens on today and the other ranges are counted', () async {
    final c = await _start();
    expect(c.day, KdsDay.today);
    expect(_codes(c), contains('ORD-TODAY'));
    expect(_codes(c), isNot(contains('ORD-YESTERDAY')));
    expect(_codes(c), isNot(contains('ORD-OLD')));
    final base = c.countDay(KdsDay.today);
    expect(c.countDay(KdsDay.week), base + 1);
    expect(c.countDay(KdsDay.all), base + 2);
    c.dispose();
  });

  test('"7 ngày" adds yesterday and "Mọi ngày" adds the old ones', () async {
    final c = await _start();
    c.setDay(KdsDay.week);
    expect(_codes(c), containsAll(['ORD-TODAY', 'ORD-YESTERDAY']));
    expect(_codes(c), isNot(contains('ORD-OLD')));
    c.setDay(KdsDay.all);
    expect(_codes(c), contains('ORD-OLD'));
    c.dispose();
  });

  test('just after midnight the evening before still counts as today', () async {
    // 00:30: the trading day began at 04:00 the day before, so an order from 23:30 is still on the board.
    final c = await _start(now: DateTime(2026, 12, 20, 0, 30));
    expect(_codes(c), contains('ORD-TODAY'));
    c.dispose();
  });

  test('the queue counts and the table list follow the day', () async {
    final c = await _start();
    final today = c.countQuick(KdsQuick.all);
    c.setDay(KdsDay.all);
    expect(c.countQuick(KdsQuick.all), today + 2);
    c.dispose();
  });

  test('"Hôm qua" and a picked date show that day only', () async {
    final c = await _start();
    c.setDay(KdsDay.yesterday);
    expect(_codes(c), contains('ORD-YESTERDAY'));
    expect(_codes(c), isNot(contains('ORD-TODAY')));
    expect(c.countDay(KdsDay.yesterday), 1);
    c.pickDate(DateTime.now().subtract(const Duration(days: 9)));
    expect(c.day, KdsDay.picked);
    c.pickDate(DateTime(2026, 12, 20, 22));
    expect(_codes(c), contains('ORD-TODAY'));
    expect(_codes(c), isNot(contains('ORD-YESTERDAY')));
    c.pickDate(DateTime(2026, 12, 19));
    expect(_codes(c), contains('ORD-YESTERDAY'));
    expect(_codes(c), isNot(contains('ORD-TODAY')));
    c.dispose();
  });

  testWidgets(
    'the board names the day on one button and the menu has the counts',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = await _start();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: KdsBoard(controller: c)),
        ),
      );
      final base = c.countDay(KdsDay.today);
      expect(find.text('Ngày: Hôm nay'), findsOneWidget);
      expect(find.text('ORD-OLD'), findsNothing);

      await tester.tap(find.byKey(const Key('kds-day')));
      await tester.pumpAndSettle();
      expect(find.text('Hôm nay ($base)'), findsOneWidget);
      expect(find.text('Hôm qua (1)'), findsOneWidget);
      expect(find.text('7 ngày (${base + 1})'), findsOneWidget);
      await tester.tap(find.byKey(const Key('day-menu-all')));
      await tester.pumpAndSettle();
      expect(find.text('Ngày: Mọi ngày'), findsOneWidget);
      expect(find.textContaining('ORD-OLD'), findsWidgets);
    },
  );
}
