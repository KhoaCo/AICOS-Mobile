import 'package:aicos_mobile/desktop/desktop_kds_history_controller.dart';
import 'package:aicos_mobile/desktop/kds_source.dart';
import 'package:aicos_mobile/desktop/main_kds_history_source.dart';
import 'package:aicos_mobile/widgets/desktop/kds_history_view.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The finished tickets the Backend returns, as the history page reads them.
class _FakeHistory implements KdsHistorySource {
  _FakeHistory(this.rows);
  final List<KdsTicket> rows;

  @override
  bool get hasMore => false;
  @override
  Future<List<KdsTicket>> fetch() async => rows;
  @override
  Future<List<KdsTicket>> fetchMore() async => const [];
  @override
  Future<KdsTicket> detail(String id) async =>
      rows.firstWhere((t) => t.id == id);
  @override
  void dispose() {}
}

KdsTicket _ticket(
  String code,
  DateTime createdLocal, {
  String status = 'Completed',
}) => KdsTicket({
  'ticket': {
    'id': 'id-$code',
    'orderId': 'order-$code',
    'orderCode': code,
    'tableNumber': 'A1',
    'status': status,
    'remakeCount': 0,
    'totalCups': 1,
    'createdAtUtc': createdLocal.toUtc().toIso8601String(),
  },
  'fulfillmentMode': 'WholeOrder',
  'recoveryHoldReason': null,
  'cancellationPending': false,
  'acceptance': null,
});

// Now is Sunday 20/12 at 14:30: the bar's day began at 04:00 today.
final _now = DateTime(2026, 12, 20, 14, 30);

Future<DesktopKdsHistoryController> _start({DateTime? now}) async {
  final c = DesktopKdsHistoryController(
    source: _FakeHistory([
      _ticket('ORD-TODAY', DateTime(2026, 12, 20, 9)),
      _ticket(
        'ORD-NIGHT',
        DateTime(2026, 12, 20, 1, 15),
      ), // after midnight, still yesterday's evening
      _ticket('ORD-YESTERDAY', DateTime(2026, 12, 19, 18)),
      _ticket('ORD-TWO-DAYS', DateTime(2026, 12, 18, 11)),
      _ticket('ORD-OLD', DateTime(2026, 12, 8, 11)),
    ]),
    actorName: 'Barista',
    now: () => now ?? _now,
  );
  c.setScope(KdsHistoryScope.all);
  await c.load();
  return c;
}

List<String> _codes(DesktopKdsHistoryController c) => [
  for (final t in c.shown) t.ticket.code,
];

void main() {
  test('it opens on every day, as before', () async {
    final c = await _start();
    expect(c.day, KdsHistoryDay.all);
    expect(_codes(c), hasLength(5));
    c.dispose();
  });

  test(
    '"Hôm nay" and "Hôm qua" follow the bar day that starts at 04:00',
    () async {
      final c = await _start();
      c.setDay(KdsHistoryDay.today);
      expect(_codes(c), ['ORD-TODAY']);
      c.setDay(KdsHistoryDay.yesterday);
      expect(_codes(c), ['ORD-NIGHT', 'ORD-YESTERDAY']);
      c.dispose();
    },
  );

  test('"7 ngày" leaves out what is older, and the days are counted', () async {
    final c = await _start();
    c.setDay(KdsHistoryDay.week);
    expect(
      _codes(c),
      containsAll(['ORD-TODAY', 'ORD-YESTERDAY', 'ORD-TWO-DAYS']),
    );
    expect(_codes(c), isNot(contains('ORD-OLD')));
    expect(c.countDay(KdsHistoryDay.today), 1);
    expect(c.countDay(KdsHistoryDay.yesterday), 2);
    expect(c.countDay(KdsHistoryDay.week), 4);
    expect(c.countDay(KdsHistoryDay.all), 5);
    c.dispose();
  });

  test(
    'a picked date shows that day only, and the scope counts follow the day',
    () async {
      final c = await _start();
      c.pickDate(DateTime(2026, 12, 18, 23, 59));
      expect(c.day, KdsHistoryDay.picked);
      expect(_codes(c), ['ORD-TWO-DAYS']);
      expect(c.count(KdsHistoryScope.all), 1);
      c.pickDate(DateTime(2026, 12, 8));
      expect(_codes(c), ['ORD-OLD']);
      c.dispose();
    },
  );

  test(
    'just after midnight "Hôm nay" still means the evening before',
    () async {
      final c = await _start(now: DateTime(2026, 12, 20, 1, 40));
      c.setDay(KdsHistoryDay.today);
      expect(_codes(c), ['ORD-NIGHT', 'ORD-YESTERDAY']);
      c.dispose();
    },
  );

  testWidgets('the day menu narrows the list and the picked day is named', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = await _start();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: c,
            builder: (context, _) => KdsHistoryView(controller: c),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-ticket-ORD-OLD')), findsOneWidget);

    await tester.tap(find.byKey(const Key('history-day')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('history-day-yesterday')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-ticket-ORD-OLD')), findsNothing);
    expect(
      find.byKey(const Key('history-ticket-ORD-YESTERDAY')),
      findsOneWidget,
    );
    expect(find.text('Ngày: Hôm qua'), findsOneWidget);

    c.pickDate(DateTime(2026, 12, 18));
    await tester.pumpAndSettle();
    expect(find.text('Ngày: 18/12'), findsOneWidget);
    expect(
      find.byKey(const Key('history-ticket-ORD-TWO-DAYS')),
      findsOneWidget,
    );
    c.dispose();
  });
}
