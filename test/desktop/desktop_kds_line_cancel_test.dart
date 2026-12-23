import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/desktop/kds_source.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/desktop/kds_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A kitchen where some drinks of a waiting order can be cancelled: the queue keeps the ticket, with fewer drinks, as the Backend's
/// ReduceLines does.
class _ReducingKitchen extends DemoKitchen {
  /// Order code → product name → how many of it are taken off.
  final taken = <String, Map<String, int>>{};

  @override
  Future<List<KdsTicket>> fetch() async => [
    for (final t in await super.fetch()) _reduced(t),
  ];

  KdsTicket _reduced(KdsTicket t) {
    final off = taken[t.ticket.code];
    if (off == null) return t;
    final items = [
      for (final item in t.items)
        {
          ...item,
          'quantity':
              (item['quantity'] as int) - (off[item['productName']] ?? 0),
        },
    ].where((i) => (i['quantity'] as int) > 0).toList();
    return KdsTicket({...t.row, 'items': items});
  }
}

Future<(_ReducingKitchen, DesktopKdsController, KdsTicket)> _start() async {
  final kitchen = _ReducingKitchen();
  final controller = DesktopKdsController(
    source: DemoKdsSource(kitchen),
    actorName: 'Barista',
  );
  await controller.load();
  // A ticket with more than one drink, so one can be taken off and the ticket stays.
  final ticket = controller.tickets.firstWhere(
    (t) => t.items.fold<int>(0, (s, i) => s + (i['quantity'] as int)) > 1,
  );
  return (kitchen, controller, ticket);
}

/// Takes one of the first drink of [ticket] off.
String _takeOne(_ReducingKitchen kitchen, KdsTicket ticket) {
  final name = ticket.items.first['productName'] as String;
  kitchen.taken[ticket.ticket.code] = {name: 1};
  return name;
}

void main() {
  test(
    'the first read, and tickets that stay the same, make no slip',
    () async {
      final (_, c, _) = await _start();
      expect(c.lineCancelSlips, isEmpty);
      await c.refreshLive({});
      expect(c.lineCancelSlips, isEmpty);
      c.dispose();
    },
  );

  test(
    'a drink taken off a waiting ticket leaves a slip that names it',
    () async {
      final (kitchen, c, ticket) = await _start();
      final name = _takeOne(kitchen, ticket);
      await c.refreshLive({});
      expect(c.tickets.any((t) => t.id == ticket.id), isTrue);
      final slip = c.lineCancelSlips.single;
      expect(slip.code, ticket.ticket.code);
      expect(slip.location, ticket.ticket.location);
      expect(slip.text, startsWith('1 $name'));
      // A later read with nothing new does not add it again.
      await c.refreshLive({});
      expect(c.lineCancelSlips, hasLength(1));
      expect(c.cancelSlips, isEmpty);
      c.dispose();
    },
  );

  test('a second cut on the same ticket is added to its slip', () async {
    final (kitchen, c, ticket) = await _start();
    final name = _takeOne(kitchen, ticket);
    await c.refreshLive({});
    kitchen.taken[ticket.ticket.code] = {name: 2};
    await c.refreshLive({});
    final slip = c.lineCancelSlips.single;
    expect(slip.lines, hasLength(2));
    c.dispose();
  });

  test('"Đã biết" clears the slip and it does not come back', () async {
    final (kitchen, c, ticket) = await _start();
    _takeOne(kitchen, ticket);
    await c.refreshLive({});
    c.acknowledgeLineCancel(ticket.id);
    expect(c.lineCancelSlips, isEmpty);
    await c.refreshLive({});
    expect(c.lineCancelSlips, isEmpty);
    c.dispose();
  });

  test('a ticket read without its lines is never compared', () {
    final bare = KdsTicket({
      'ticket': {
        'id': 't',
        'orderId': 'o',
        'orderCode': 'X',
        'status': 'Pending',
      },
      'fulfillmentMode': 'WholeOrder',
    });
    expect(kdsLinesOf(bare), isEmpty);
    final listRow = KdsTicket({
      'ticket': {
        'id': 't',
        'orderId': 'o',
        'orderCode': 'X',
        'status': 'Pending',
        'items': [
          {'productId': 'p1', 'productName': 'Latte', 'quantity': 2},
          {
            'productId': 'p1',
            'productName': 'Latte',
            'quantity': 1,
            'note': 'ít đá',
          },
        ],
      },
      'fulfillmentMode': 'WholeOrder',
    });
    final lines = kdsLinesOf(listRow);
    expect(lines, hasLength(2));
    expect(lines['p1|']!.quantity, 2);
    expect(lines['p1|ít đá']!.name, 'Latte (ít đá)');
  });

  testWidgets('the board shows the slip until it is seen', (tester) async {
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
    expect(find.textContaining('Món bị hủy'), findsNothing);

    final name = _takeOne(kitchen, ticket);
    await tester.runAsync(() => c.refreshLive({}));
    await tester.pumpAndSettle();
    final code = ticket.ticket.code;
    expect(find.byKey(Key('kds-line-cancel-$code')), findsOneWidget);
    expect(find.textContaining('bỏ 1 $name'), findsOneWidget);

    await tester.tap(find.byKey(Key('kds-line-cancel-seen-$code')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('kds-line-cancel-$code')), findsNothing);
  });
}
