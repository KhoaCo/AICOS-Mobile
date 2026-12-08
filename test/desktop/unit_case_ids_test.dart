import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/desktop/desktop_layout.dart';
import 'package:flutter_test/flutter_test.dart';

// Approved Test Case IDs DES-*. Oracle: SOURCE CONTRACT / current source behaviour.
// DES-DEMO-002 is not here: DemoKitchen has no way to create a Brewing ticket without an acceptance.

DesktopUser _user(Set<DesktopWorkspace> workspaces) =>
    DesktopUser(id: 'u', name: 'Test', roleLabel: 'Test', branchId: 'b', branchName: 'B', workspaces: workspaces);

const _pending = 'demo-ticket-1';
const _accepted = 'demo-ticket-4';

Future<DesktopKdsController> _kds(DemoKitchen kitchen, String? id) async {
  final controller = DesktopKdsController(source: DemoKdsSource(kitchen), actorName: 'Tester');
  addTearDown(controller.dispose);
  await controller.load();
  controller.select(id);
  await pumpEventQueue();
  return controller;
}

void _accept(DemoKitchen kitchen, String id, {String status = 'Pending', int cycle = 0}) =>
    kitchen.accept(id, actorName: 'Tester', expectedStatus: status, expectedCycle: cycle);

void _ready(DemoKitchen kitchen, String id, {String status = 'Brewing', int cycle = 0}) =>
    kitchen.markReady(id, expectedStatus: status, expectedCycle: cycle);

final _conflict = throwsA(isA<KdsConflict>());

void main() {
  group('MD-DES-UT-14 DesktopUser.can', () {
    test('DES-AUTH-001 [N] an included workspace is allowed, an absent one is not', () {
      final user = _user({DesktopWorkspace.cashier});
      expect(user.can(DesktopWorkspace.cashier), isTrue);
      expect(user.can(DesktopWorkspace.barista), isFalse);
    });

    test('DES-AUTH-002 [B] an empty set allows nothing, a full set allows both', () {
      for (final workspace in DesktopWorkspace.values) {
        expect(_user({}).can(workspace), isFalse);
        expect(_user(DesktopWorkspace.values.toSet()).can(workspace), isTrue);
      }
    });
  });

  group('MD-DES-UT-15 DesktopDemoAccounts.passwordOk', () {
    test('DES-AUTH-003 [N] the current and the legacy demo password pass', () {
      expect(DesktopDemoAccounts.passwordOk(DesktopDemoAccounts.password), isTrue);
      expect(DesktopDemoAccounts.passwordOk(DesktopDemoAccounts.legacyPassword), isTrue);
    });

    test('DES-AUTH-004 [A] other, empty or case-changed input fails', () {
      for (final value in ['other', '', DesktopDemoAccounts.password.toLowerCase()]) {
        expect(DesktopDemoAccounts.passwordOk(value), isFalse);
      }
    });
  });

  group('MD-DES-UT-18 KDS commandable guard (through canAccept / canPrint)', () {
    test('DES-KDS-001 [N] a ticket with no cancellation and no hold takes commands', () async {
      expect((await _kds(DemoKitchen(), _pending)).canAccept, isTrue);
      expect((await _kds(DemoKitchen(), _accepted)).canPrint, isTrue);
    });

    test('DES-KDS-002 [A] no ticket, a pending cancellation or a hold takes none', () async {
      final none = await _kds(DemoKitchen(), null);
      expect(none.canAccept, isFalse);
      expect(none.canPrint, isFalse);
      final cancelled = DemoKitchen()..flag(_pending, cancellationPending: true);
      expect((await _kds(cancelled, _pending)).canAccept, isFalse);
      final held = DemoKitchen()..flag(_accepted, hold: 'review');
      expect((await _kds(held, _accepted)).canPrint, isFalse);
    });

    test('DES-KDS-003 [B] an empty-string hold still counts as a hold; clearing the flags frees the ticket', () async {
      final held = DemoKitchen()..flag(_pending, hold: '');
      expect((await _kds(held, _pending)).canAccept, isFalse);
      held.flag(_pending);
      expect((await _kds(held, _pending)).canAccept, isTrue);
    });
  });

  group('AT-DES-01 DesktopSize.ofWidth', () {
    test('DES-LAYOUT-001 [B] 959, 960, 1279 and 1280', () {
      expect([959.0, 960.0, 1279.0, 1280.0].map(DesktopSize.ofWidth), [DesktopSize.compact, DesktopSize.medium, DesktopSize.medium, DesktopSize.wide]);
    });

    test('DES-LAYOUT-002 [A] negative, NaN and infinite widths', () {
      expect([-1.0, double.nan, double.infinity].map(DesktopSize.ofWidth), [DesktopSize.compact, DesktopSize.compact, DesktopSize.wide]);
    });
  });

  group('AT-DES-02/03 DemoKitchen.accept and markReady', () {
    test('DES-DEMO-001 [N] accepting a pending ticket starts brewing and records who and when', () {
      final now = DateTime.utc(2026, 12, 8, 3);
      final kitchen = DemoKitchen(now: () => now);
      _accept(kitchen, _pending);
      final ticket = kitchen.peek(_pending)!.ticket;
      expect(ticket.status, 'Brewing');
      expect(ticket.acceptance!['acceptedName'], 'Tester');
      expect(ticket.acceptance!['acceptedAtUtc'], now.toIso8601String());
    });

    test('DES-DEMO-003 [A] stale, taken, flagged or unsupported tickets are refused', () {
      final kitchen = DemoKitchen();
      expect(() => _accept(kitchen, _pending, status: 'Brewing'), _conflict);
      expect(() => _accept(kitchen, _pending, cycle: 1), _conflict);
      expect(() => _accept(kitchen, _accepted, status: 'Brewing'), _conflict);
      kitchen.flag(_pending, cancellationPending: true);
      expect(() => _accept(kitchen, _pending), _conflict);
      kitchen.flag(_pending, hold: 'review');
      expect(() => _accept(kitchen, _pending), _conflict);
      _ready(kitchen, _accepted);
      expect(() => _accept(kitchen, _accepted, status: 'ReadyForPickup'), _conflict);
    });

    test('DES-DEMO-004 [N] an accepted brewing ticket can be marked ready', () {
      final now = DateTime.utc(2026, 12, 8, 3);
      final kitchen = DemoKitchen(now: () => now);
      _ready(kitchen, _accepted);
      final ticket = kitchen.peek(_accepted)!.ticket;
      expect(ticket.status, 'ReadyForPickup');
      expect(ticket.acceptance!['completedAtUtc'], now.toIso8601String());
    });

    test('DES-DEMO-005 [A] not accepted, stale or flagged tickets cannot be marked ready', () {
      final kitchen = DemoKitchen();
      expect(() => _ready(kitchen, _pending, status: 'Pending'), _conflict);
      expect(() => _ready(kitchen, _pending), _conflict);
      expect(() => _ready(kitchen, _accepted, cycle: 1), _conflict);
      kitchen.flag(_accepted, cancellationPending: true);
      expect(() => _ready(kitchen, _accepted), _conflict);
      kitchen.flag(_accepted, hold: 'review');
      expect(() => _ready(kitchen, _accepted), _conflict);
      expect(kitchen.peek(_accepted)!.ticket.status, 'Brewing');
    });

    test('DES-DEMO-006 [B] a local fixed clock is written as UTC', () {
      final local = DateTime(2026, 12, 8, 10, 30);
      final kitchen = DemoKitchen(now: () => local);
      _accept(kitchen, _pending);
      final written = kitchen.peek(_pending)!.ticket.acceptance!['acceptedAtUtc'] as String;
      expect(written, local.toUtc().toIso8601String());
      expect(written, endsWith('Z'));
    });
  });
}
