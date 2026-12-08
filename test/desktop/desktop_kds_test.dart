import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_test_helpers.dart';

class _CountingKitchen extends DemoKitchen {
  int accepts = 0;
  int readies = 0;

  /// A slow answer, so a second click arrives while the first command is still being confirmed by a re-read.
  Duration delay = Duration.zero;

  @override
  Future<List<KdsTicket>> fetch() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return super.fetch();
  }

  @override
  void accept(
    String id, {
    required String actorName,
    required String expectedStatus,
    required int expectedCycle,
  }) {
    accepts++;
    super.accept(
      id,
      actorName: actorName,
      expectedStatus: expectedStatus,
      expectedCycle: expectedCycle,
    );
  }

  @override
  void markReady(
    String id, {
    required String expectedStatus,
    required int expectedCycle,
  }) {
    readies++;
    super.markReady(
      id,
      expectedStatus: expectedStatus,
      expectedCycle: expectedCycle,
    );
  }
}

Future<void> _select(WidgetTester tester, String code) async {
  final tile = find.byKey(Key('kds-ticket-$code'));
  await tester.ensureVisible(tile);
  await tester.tap(tile);
  await tester.pump();
}

void main() {
  testWidgets('a barista sees the queue in three columns', (tester) async {
    setWindow(tester, const Size(1366, 768));
    await pumpDesktop(tester, account: 'PC3001');
    // Wide: the three column headings are on screen together (the status chips repeat two of the words).
    expect(find.text('Chờ tiếp nhận'), findsWidgets);
    expect(find.text('Đang pha'), findsOneWidget);
    expect(find.text('Sẵn sàng'), findsOneWidget);
    expect(find.byKey(const Key('kds-ticket-BK-2041')), findsOneWidget);
    expect(find.byKey(const Key('kds-ticket-BK-2038')), findsOneWidget);
    // The Cashier workspace is not offered to this role.
    expect(find.byKey(const Key('desktop-nav-cashier')), findsNothing);
    expect(find.byKey(const Key('desktop-nav-barista')), findsOneWidget);
  });

  testWidgets('accepting moves the ticket to Đang pha under the barista name', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = _CountingKitchen();
    await pumpDesktop(tester, account: 'PC3001', kitchen: kitchen);
    await _select(tester, 'BK-2041');
    await tester.tap(find.byKey(const Key('kds-accept')));
    await tester.pump();
    await tester.pump();
    expect(kitchen.accepts, 1);
    expect(find.textContaining('Đã tiếp nhận BK-2041'), findsOneWidget);
    expect(find.textContaining('Tiếp nhận: Pha chế Quận 1'), findsOneWidget);
    // Now finishing is offered, accepting is not.
    expect(find.byKey(const Key('kds-ready')), findsOneWidget);
    expect(find.byKey(const Key('kds-accept')), findsNothing);
  });

  testWidgets('a double click on accept sends one command', (tester) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = _CountingKitchen();
    await pumpDesktop(tester, account: 'PC3001', kitchen: kitchen);
    await _select(tester, 'BK-2041');
    kitchen.delay = const Duration(milliseconds: 200);
    final accept = find.byKey(const Key('kds-accept'));
    await tester.tap(accept);
    await tester.tap(accept, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(kitchen.accepts, 1);
  });

  testWidgets('finishing needs a confirmation; closing it does nothing', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = _CountingKitchen();
    await pumpDesktop(tester, account: 'PC3001', kitchen: kitchen);
    await _select(tester, 'BK-2038');
    await tester.tap(find.byKey(const Key('kds-ready')));
    await tester.pumpAndSettle();
    expect(find.text('Hoàn thành toàn bộ món?'), findsOneWidget);
    // Escape is a "no", never a "yes".
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(kitchen.readies, 0);
    expect(find.byKey(const Key('kds-ready')), findsOneWidget);

    await tester.tap(find.byKey(const Key('kds-ready')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoàn thành'));
    await tester.pumpAndSettle();
    expect(kitchen.readies, 1);
    expect(find.textContaining('Đã hoàn thành BK-2038'), findsOneWidget);
    expect(find.byKey(const Key('kds-ready')), findsNothing);
  });

  testWidgets('Enter on a ticket selects it and never starts work', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = _CountingKitchen();
    await pumpDesktop(tester, account: 'PC3001', kitchen: kitchen);
    await _select(tester, 'BK-2041');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(kitchen.accepts, 0);
    expect(kitchen.readies, 0);
  });

  testWidgets('a ticket someone else took is refused and the list is re-read', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = DemoKitchen();
    await pumpDesktop(tester, account: 'PC3001', kitchen: kitchen);
    await _select(tester, 'BK-2042');
    final id = (await kitchen.fetch())
        .firstWhere((t) => t.ticket.code == 'BK-2042')
        .id;
    kitchen.takeBy(id, 'Người khác');

    await tester.tap(find.byKey(const Key('kds-accept')));
    await tester.pump();
    await tester.pump();
    expect(
      find.textContaining('đã thay đổi hoặc người khác đã tiếp nhận'),
      findsOneWidget,
    );
    // The list was re-read: the ticket is now under the other barista and the screen keeps working.
    expect(find.textContaining('Tiếp nhận: Người khác'), findsOneWidget);
    expect(find.byKey(const Key('kds-ready')), findsOneWidget);
  });

  testWidgets('a failed load shows the error with retry, then recovers', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = DemoKitchen()..failLoads = 1;
    await pumpDesktop(tester, account: 'PC3001', kitchen: kitchen);
    expect(find.text('Chưa tải được phiếu'), findsOneWidget);
    expect(find.byKey(const Key('kds-ticket-BK-2041')), findsNothing);
    await tester.tap(find.text('Thử lại'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Chưa tải được phiếu'), findsNothing);
    expect(find.byKey(const Key('kds-ticket-BK-2041')), findsOneWidget);
  });

  testWidgets(
    'a failure after the first load keeps the old list and offers retry',
    (tester) async {
      setWindow(tester, const Size(1366, 768));
      final kitchen = DemoKitchen();
      await pumpDesktop(tester, account: 'PC3001', kitchen: kitchen);
      kitchen.failLoads = 1;
      await tester.tap(find.byKey(const Key('kds-refresh')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('kds-ticket-BK-2041')), findsOneWidget);
      expect(
        find.textContaining('Không tải được phiếu pha chế'),
        findsOneWidget,
      );
      // While the error stands, commands stay off until the list is read again.
      await _select(tester, 'BK-2041');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('kds-accept')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Thử lại'));
      await tester.pump();
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('kds-accept')))
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('the selected ticket survives resizing across all three layouts', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final benches = <DesktopWorkbench>[];
    await pumpDesktop(tester, account: 'PC3001', workbenches: benches);
    await _select(tester, 'BK-2042');
    expect(benches.single.kds!.selected?.ticket.code, 'BK-2042');

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    expect(find.textContaining('Tiếp nhận đơn'), findsWidgets);
    expect(benches.single.kds!.selected?.ticket.code, 'BK-2042');

    tester.view.physicalSize = const Size(640, 480);
    await tester.pump();
    // A narrow window shows the detail on its own, with a way back to the list.
    expect(find.byKey(const Key('kds-detail-back')), findsOneWidget);
    expect(find.text('BK-2042'), findsOneWidget);

    await tester.tap(find.byKey(const Key('kds-detail-back')));
    await tester.pump();
    expect(find.byKey(const Key('kds-ticket-BK-2042')), findsOneWidget);
    expect(benches.single.kds!.selected, isNull);

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('kds-ticket-BK-2042')), findsOneWidget);
  });

  testWidgets('the table filter narrows the queue and can be cleared', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final benches = <DesktopWorkbench>[];
    await pumpDesktop(tester, account: 'PC3001', workbenches: benches);
    benches.single.kds!.filterTable('S02');
    await tester.pump();
    expect(find.byKey(const Key('kds-ticket-BK-2041')), findsOneWidget);
    expect(find.byKey(const Key('kds-ticket-BK-2042')), findsNothing);
    benches.single.kds!.filterTable(null);
    await tester.pump();
    expect(find.byKey(const Key('kds-ticket-BK-2042')), findsOneWidget);
  });

  testWidgets(
    'a ticket under cancellation or recovery hold cannot be accepted',
    (tester) async {
      setWindow(tester, const Size(1366, 768));
      final kitchen = DemoKitchen();
      final benches = <DesktopWorkbench>[];
      await pumpDesktop(
        tester,
        account: 'PC3001',
        kitchen: kitchen,
        workbenches: benches,
      );
      final kds = benches.single.kds!;
      final tickets = await kitchen.fetch();
      kitchen.flag(
        tickets.firstWhere((t) => t.ticket.code == 'BK-2041').id,
        cancellationPending: true,
      );
      kitchen.flag(
        tickets.firstWhere((t) => t.ticket.code == 'BK-2042').id,
        hold: 'LeaseExpired',
      );
      await tester.tap(find.byKey(const Key('kds-refresh')));
      await tester.pump();
      await tester.pump();
      await _select(tester, 'BK-2041');
      await tester.pump();
      expect(kds.canAccept, isFalse);
      expect(find.textContaining('xác minh hủy'), findsWidgets);
      await _select(tester, 'BK-2042');
      await tester.pump();
      expect(kds.canAccept, isFalse);
      expect(find.textContaining('quản lý kiểm tra phục hồi'), findsOneWidget);
      // A ticket without a flag can still be taken.
      await _select(tester, 'BK-2043');
      await tester.pump();
      expect(kds.canAccept, isTrue);
    },
  );

  testWidgets('a cashier-only account cannot open the Barista workspace', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final session = await pumpDesktop(tester, account: 'NV1024');
    expect(find.byKey(const Key('desktop-nav-barista')), findsNothing);
    expect(session.select(DesktopWorkspace.barista), isFalse);
    expect(find.text('Hàng chờ pha chế'), findsNothing);
  });
}
