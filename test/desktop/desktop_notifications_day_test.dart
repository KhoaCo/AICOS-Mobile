import 'package:aicos_mobile/desktop/desktop_shifts_controller.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/desktop/notifications_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 23/12/2026 10:00 in Vietnam.
final _now = DateTime.utc(2026, 12, 23, 3);

JsonObject _notice(String id, DateTime vnTime, {String kind = 'NewOrder'}) => {
  'id': id,
  'kind': kind,
  'title': 'Đơn mới $id',
  'body': 'Đơn đã thanh toán, cần pha.',
  'createdAtUtc': vnTime.subtract(const Duration(hours: 7)).toIso8601String(),
  'isRead': true,
};

/// Today twice (one just after midnight, Vietnam time), yesterday, five days ago, a month ago, and one without a time.
List<JsonObject> _items() => [
  _notice('today-1', DateTime.utc(2026, 12, 23, 9, 30)),
  _notice('today-2', DateTime.utc(2026, 12, 23, 0, 10)),
  _notice('yday', DateTime.utc(2026, 12, 22, 23, 50), kind: 'Remake'),
  _notice('d5', DateTime.utc(2026, 12, 18, 12)),
  _notice('old', DateTime.utc(2026, 11, 20, 12)),
  {..._notice('x', DateTime.utc(2026, 12, 23)), 'createdAtUtc': null},
];

Future<DesktopNotificationsController> _loaded() async {
  final c = DesktopNotificationsController(
    read: () async => {'items': _items()},
    filters: NoticeFilter.barista,
    now: () => _now,
  );
  await c.load();
  return c;
}

List<String> _ids(DesktopNotificationsController c) => [
  for (final i in c.shown) '${i['id']}',
];

void main() {
  test('every day is shown until the list is narrowed', () async {
    final c = await _loaded();
    expect(c.dayRange, NoticeDayRange.all);
    expect(c.shown, hasLength(6));
    c.dispose();
  });

  test('today, yesterday and 7 days go by the Vietnamese day', () async {
    final c = await _loaded();
    c.setDayRange(NoticeDayRange.today);
    expect(_ids(c), ['today-1', 'today-2']);
    c.setDayRange(NoticeDayRange.yesterday);
    expect(_ids(c), ['yday']);
    c.setDayRange(NoticeDayRange.week);
    expect(_ids(c), ['today-1', 'today-2', 'yday', 'd5']);
    expect(c.countDay(NoticeDayRange.today), 2);
    expect(c.countDay(NoticeDayRange.all), 6);
    c.dispose();
  });

  test('a picked day shows that day only', () async {
    final c = await _loaded();
    c.pickDay(DateTime(2026, 11, 20));
    expect(c.dayRange, NoticeDayRange.picked);
    expect(_ids(c), ['old']);
    c.dispose();
  });

  test('the day filter works with the kind and the counts follow it', () async {
    final c = await _loaded();
    c.setDayRange(NoticeDayRange.week);
    expect(c.count(NoticeFilter.newOrder), 3);
    expect(c.count(NoticeFilter.remake), 1);
    c.setFilter(NoticeFilter.newOrder);
    expect(_ids(c), ['today-1', 'today-2', 'd5']);
    expect(c.countDay(NoticeDayRange.today), 2);
    c.dispose();
  });

  test('narrowing the days goes back to the first page', () async {
    final c = await _loaded();
    // Seven notifications: two pages of six.
    c.items = [..._items(), _notice('extra', DateTime.utc(2026, 12, 23, 8))];
    c.setPage(1);
    expect(c.page, 1);
    c.setDayRange(NoticeDayRange.today);
    expect(c.page, 0);
    c.dispose();
  });

  testWidgets('the day menu narrows the list', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = await _loaded();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: c,
            builder: (_, _) =>
                NotificationsView(notifications: c, actionFor: (_) => null),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('notices-day')), findsOneWidget);
    expect(find.textContaining('Mọi ngày'), findsOneWidget);

    await tester.tap(find.byKey(const Key('notices-day')));
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay (2)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('day-menu-yesterday')));
    await tester.pumpAndSettle();
    expect(c.dayRange, NoticeDayRange.yesterday);
    expect(find.text('Đơn mới yday'), findsWidgets);
    expect(find.text('Đơn mới today-1'), findsNothing);
  });
}
