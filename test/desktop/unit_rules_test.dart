import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DesktopSize.ofWidth', () {
    test('classifies width boundary values', () {
      expect(DesktopSize.ofWidth(959), DesktopSize.compact);
      expect(DesktopSize.ofWidth(960), DesktopSize.medium);
      expect(DesktopSize.ofWidth(1279), DesktopSize.medium);
      expect(DesktopSize.ofWidth(1280), DesktopSize.wide);
    });
  });

  group('DemoKitchen transitions', () {
    test(
      'accept and markReady record the deterministic whole-ticket states',
      () async {
        final now = DateTime.utc(2026, 12, 8, 2, 30);
        final kitchen = DemoKitchen(now: () => now)
          ..addOrder(
            orderCode: 'TEST-1',
            tableCode: 'A1',
            items: [(name: 'Latte', quantity: 1, note: null)],
          );
        final ticket = (await kitchen.fetch()).singleWhere(
          (item) => item.ticket.code == 'TEST-1',
        );

        kitchen.accept(
          ticket.id,
          actorName: 'Test Barista',
          expectedStatus: 'Pending',
          expectedCycle: 0,
        );
        final accepted = kitchen.peek(ticket.id)!;
        expect(accepted.ticket.status, 'Brewing');
        expect(accepted.row['acceptance']['acceptedName'], 'Test Barista');
        expect(
          accepted.row['acceptance']['acceptedAtUtc'],
          now.toIso8601String(),
        );

        kitchen.markReady(
          ticket.id,
          expectedStatus: 'Brewing',
          expectedCycle: 0,
        );
        final ready = kitchen.peek(ticket.id)!;
        expect(ready.ticket.status, 'ReadyForPickup');
        expect(
          ready.row['acceptance']['completedAtUtc'],
          now.toIso8601String(),
        );
      },
    );

    test(
      'rejects stale status and cycle without changing the ticket',
      () async {
        final kitchen = DemoKitchen()
          ..addOrder(
            orderCode: 'TEST-2',
            tableCode: null,
            items: [(name: 'Tea', quantity: 1, note: null)],
          );
        final ticket = (await kitchen.fetch()).singleWhere(
          (item) => item.ticket.code == 'TEST-2',
        );

        expect(
          () => kitchen.accept(
            ticket.id,
            actorName: 'Test Barista',
            expectedStatus: 'Brewing',
            expectedCycle: 1,
          ),
          throwsA(isA<KdsConflict>()),
        );
        expect(kitchen.peek(ticket.id)!.ticket.status, 'Pending');
      },
    );
  });
}
