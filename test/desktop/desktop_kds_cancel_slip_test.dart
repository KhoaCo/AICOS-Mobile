import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/desktop/kds_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A kitchen where an order can be cancelled: the queue stops listing it, and reading that one ticket says `Cancelled`; or served, which
/// also drops it from the queue but reads `Completed`.
class _CancellableKitchen extends DemoKitchen {
  final cancelled = <String>{};
  final served = <String>{};

  @override
  Future<List<KdsTicket>> fetch() async => [
    for (final t in await super.fetch())
      if (!cancelled.contains(t.ticket.code) && !served.contains(t.ticket.code))
        t,
  ];

  @override
  KdsTicket? peek(String id) {
    final t = super.peek(id);
    if (t == null) return null;
    final status = cancelled.contains(t.ticket.code)
        ? 'Cancelled'
        : served.contains(t.ticket.code)
        ? 'Completed'
        : null;
    return status == null
        ? t
        : KdsTicket({
            ...t.row,
            'ticket': {...t.ticket.data, 'status': status},
          });
  }
}

Future<(_CancellableKitchen, DesktopKdsController, KdsTicket)> _start() async {
  final kitchen = _CancellableKitchen();
  final controller = DesktopKdsController(
    source: DemoKdsSource(kitchen),
    actorName: 'Barista',
  );
  await controller.load();
  final ticket = controller.tickets.firstWhere((t) => t.table != null);
  return (kitchen, controller, ticket);
}

void main() {
  test('the first read, and tickets that stay, make no cancel slip', () async {
    final (_, c, _) = await _start();
    expect(c.cancelSlips, isEmpty);
    await c.refreshLive({});
    expect(c.cancelSlips, isEmpty);
    c.dispose();
  });

  test('an order cancelled while the screen is open leaves a slip', () async {
    final (kitchen, c, ticket) = await _start();
    kitchen.cancelled.add(ticket.ticket.code);
    await c.refreshLive({});
    expect(c.tickets.any((t) => t.id == ticket.id), isFalse);
    expect(c.cancelSlips, hasLength(1));
    final slip = c.cancelSlips.single;
    expect(slip.code, ticket.ticket.code);
    expect(slip.location, ticket.ticket.location);
    // A later read does not add it again.
    await c.refreshLive({});
    expect(c.cancelSlips, hasLength(1));
    c.dispose();
  });

  test('an order served meanwhile leaves no slip', () async {
    final (kitchen, c, ticket) = await _start();
    kitchen.served.add(ticket.ticket.code);
    await c.refreshLive({});
    expect(c.tickets.any((t) => t.id == ticket.id), isFalse);
    expect(c.cancelSlips, isEmpty);
    c.dispose();
  });

  test('"Đã biết" clears the slip and it does not come back', () async {
    final (kitchen, c, ticket) = await _start();
    kitchen.cancelled.add(ticket.ticket.code);
    await c.refreshLive({});
    c.acknowledgeCancel(ticket.id);
    expect(c.cancelSlips, isEmpty);
    await c.refreshLive({});
    expect(c.cancelSlips, isEmpty);
    c.dispose();
  });

  testWidgets('the board shows the cancel slip until it is seen', (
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
    expect(find.textContaining('Phiếu hủy'), findsNothing);

    kitchen.cancelled.add(ticket.ticket.code);
    await tester.runAsync(() => c.refreshLive({}));
    await tester.pumpAndSettle();
    final code = ticket.ticket.code;
    expect(find.byKey(Key('kds-cancel-$code')), findsOneWidget);
    expect(find.textContaining('Đơn $code'), findsWidgets);
    expect(find.textContaining('đã bị hủy'), findsOneWidget);

    await tester.tap(find.byKey(Key('kds-cancel-seen-$code')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('kds-cancel-$code')), findsNothing);
  });
}
