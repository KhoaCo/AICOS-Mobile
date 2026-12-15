import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/desktop/kds_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A kitchen where the cashier can move an order to another table: the same ticket, another `tableNumber`.
class _MovableKitchen extends DemoKitchen {
  final moved = <String, String>{};

  @override
  Future<List<KdsTicket>> fetch() async => [
    for (final t in await super.fetch())
      if (moved[t.ticket.code] case final table?)
        KdsTicket({
          ...t.row,
          'ticket': {...t.ticket.data, 'tableNumber': table},
        })
      else
        t,
  ];
}

Future<(_MovableKitchen, DesktopKdsController, KdsTicket)> _start() async {
  final kitchen = _MovableKitchen();
  final controller = DesktopKdsController(
    source: DemoKdsSource(kitchen),
    actorName: 'Barista',
  );
  await controller.load();
  final ticket = controller.tickets.firstWhere((t) => t.table != null);
  return (kitchen, controller, ticket);
}

void main() {
  test('the first read, and a ticket that stays put, make no slip', () async {
    final (_, c, _) = await _start();
    expect(c.tableChanges, isEmpty);
    await c.refreshLive({});
    expect(c.tableChanges, isEmpty);
    c.dispose();
  });

  test('a ticket that moves table makes a slip with both tables', () async {
    final (kitchen, c, ticket) = await _start();
    kitchen.moved[ticket.ticket.code] = 'Z9';
    await c.refreshLive({});
    expect(c.tableChanges, hasLength(1));
    final change = c.tableChangeOf(ticket.id)!;
    expect(change.code, ticket.ticket.code);
    expect(change.from, ticket.table);
    expect(change.to, 'Z9');
    // The list shows the ticket at its new table.
    expect(c.tickets.firstWhere((t) => t.id == ticket.id).table, 'Z9');
    c.dispose();
  });

  test('a second move keeps the table the drink first left', () async {
    final (kitchen, c, ticket) = await _start();
    final first = ticket.table;
    kitchen.moved[ticket.ticket.code] = 'Z9';
    await c.refreshLive({});
    kitchen.moved[ticket.ticket.code] = 'Y8';
    await c.refreshLive({});
    expect(c.tableChanges, hasLength(1));
    expect(c.tableChangeOf(ticket.id)!.from, first);
    expect(c.tableChangeOf(ticket.id)!.to, 'Y8');
    c.dispose();
  });

  test('"Đã biết" clears the slip and nothing else moves', () async {
    final (kitchen, c, ticket) = await _start();
    kitchen.moved[ticket.ticket.code] = 'Z9';
    await c.refreshLive({});
    c.acknowledgeTableChange(ticket.id);
    expect(c.tableChanges, isEmpty);
    await c.refreshLive({});
    expect(c.tableChanges, isEmpty);
    c.dispose();
  });

  testWidgets('the board shows the slip and a chip on the ticket', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (kitchen, c, ticket) = await _start();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: KdsBoard(controller: c)),
      ),
    );
    expect(find.textContaining('Phiếu đổi bàn'), findsNothing);

    kitchen.moved[ticket.ticket.code] = 'Z9';
    await tester.runAsync(() => c.refreshLive({}));
    await tester.pumpAndSettle();
    final code = ticket.ticket.code;
    expect(find.byKey(Key('kds-table-change-$code')), findsOneWidget);
    expect(find.textContaining('bàn ${ticket.table} → bàn Z9'), findsOneWidget);
    expect(find.text('Đổi từ bàn ${ticket.table}'), findsOneWidget);

    await tester.tap(find.byKey(Key('kds-table-change-seen-$code')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('kds-table-change-$code')), findsNothing);
    expect(find.text('Đổi từ bàn ${ticket.table}'), findsNothing);
  });
}
