import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/widgets/desktop/kds_ticket_detail.dart';
import 'package:aicos_mobile/widgets/desktop/kds_ticket_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A customer who ordered ahead has a pickup time on the kitchen ticket; the barista must see it (Vietnam time) on the queue and in the
/// detail, and a counter or table ticket must not show it.
Future<(KdsTicket plain, KdsTicket ahead)> _tickets() async {
  final plain = (await DemoKitchen().fetch()).first;
  final ahead = KdsTicket({
    ...plain.row,
    'ticket': {
      ...plain.ticket.data,
      'scheduledPickupTimeUtc': '2026-12-18T13:15:00Z',
    },
  });
  return (plain, ahead);
}

void main() {
  test('the pickup time is read from the ticket in Vietnam time', () async {
    final (plain, ahead) = await _tickets();
    expect(plain.pickupLabel, isNull);
    expect(ahead.pickupLabel, 'Hẹn lấy 20:15');
  });

  testWidgets('the queue tile marks a pre-order with its pickup time', (
    tester,
  ) async {
    final (plain, ahead) = await _tickets();
    Future<void> show(KdsTicket t) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KdsTicketTile(ticket: t, selected: false, onSelect: () {}),
        ),
      ),
    );
    await show(ahead);
    expect(find.text('Đặt trước · Hẹn lấy 20:15'), findsOneWidget);
    await show(plain);
    expect(find.textContaining('Đặt trước'), findsNothing);
  });
}
