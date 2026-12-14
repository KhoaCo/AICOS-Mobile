import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/desktop/realtime/realtime_coordinator.dart';
import 'package:aicos_mobile/desktop/realtime/realtime_link.dart';
import 'package:aicos_mobile/desktop/recovery_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';

/// A stand-in for the SignalR connection: it records starts and stops and lets a test raise hints and state changes.
class FakeLink implements RealtimeLink {
  FakeLink(this.onHint, this.onState, this.owner);
  final HintCallback onHint;
  final void Function(RealtimeState) onState;
  final LinkLog owner;

  @override
  Future<void> start() async {
    owner.starts++;
    if (owner.failStarts > 0) {
      owner.failStarts--;
      onState(RealtimeState.offline);
      throw StateError('cannot connect');
    }
    onState(RealtimeState.connected);
  }

  @override
  Future<void> stop() async {
    owner.stops++;
    onState(RealtimeState.offline);
  }
}

class LinkLog {
  int starts = 0, stops = 0, failStarts = 0;
  FakeLink? link;

  RealtimeLinkFactory get factory =>
      ({required onHint, required onState}) =>
          link = FakeLink(onHint, onState, this);
}

class Clock {
  DateTime now = DateTime(2026, 12, 2, 9);
}

/// Moves the fake clock and the fake timers together, one tick at a time.
Future<void> advance(
  WidgetTester tester,
  Clock clock,
  Duration total, {
  Duration step = const Duration(seconds: 5),
}) async {
  var left = total;
  while (left > Duration.zero) {
    final d = left < step ? left : step;
    clock.now = clock.now.add(d);
    await tester.pump(d);
    left -= d;
  }
}

class Reads {
  final batches = <Set<String>>[];
  bool fail = false;
  Duration delay = Duration.zero;

  Future<void> call(Set<String> events) async {
    batches.add(events);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (fail) throw StateError('read failed');
  }
}

/// Coordinators of the running test: a timer left over when the test body ends fails the test, so they are stopped here, not in a tear-down.
final _live = <RealtimeCoordinator>[];

void ctest(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        for (final c in _live) {
          c.dispose();
        }
        _live.clear();
      }
    });

RealtimeCoordinator coordinator(
  Reads reads,
  LinkLog log,
  Clock clock, {
  bool withLink = true,
}) {
  final c = RealtimeCoordinator(
    refresh: reads.call,
    linkFactory: withLink ? log.factory : null,
    now: () => clock.now,
  );
  _live.add(c);
  return c;
}

void main() {
  group('coordinator', () {
    ctest('a burst of hints becomes one read that knows which events arrived', (
      tester,
    ) async {
      final reads = Reads(), log = LinkLog(), clock = Clock();
      coordinator(reads, log, clock).start();
      await tester.pump();
      log.link!.onHint('TicketStatusChanged');
      log.link!.onHint('PaymentSucceeded');
      log.link!.onHint('TicketStatusChanged');
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        reads.batches,
        isEmpty,
        reason: 'still inside the debounce window',
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(reads.batches, hasLength(1));
      expect(reads.batches.single, {'TicketStatusChanged', 'PaymentSucceeded'});
    });

    ctest('connected: a safety read every minute; offline: every 15 seconds', (
      tester,
    ) async {
      final reads = Reads(), log = LinkLog(), clock = Clock();
      final c = coordinator(reads, log, clock)..start();
      await tester.pump();
      expect(c.state, RealtimeState.connected);
      await advance(tester, clock, const Duration(seconds: 125));
      expect(reads.batches.length, 2, reason: 'one per minute while connected');

      // The connection drops and cannot be made again.
      log.failStarts = 100;
      log.link!.onState(RealtimeState.offline);
      reads.batches.clear();
      await advance(tester, clock, const Duration(seconds: 61));
      expect(c.state, RealtimeState.offline);
      expect(reads.batches.length, greaterThanOrEqualTo(3));
      expect(c.statusLabel, contains('Ngoại tuyến'));
    });

    ctest('a failed connection is retried with a growing delay, and recovers', (
      tester,
    ) async {
      final reads = Reads(), log = LinkLog(), clock = Clock();
      log.failStarts = 3;
      final c = coordinator(reads, log, clock)..start();
      await tester.pump();
      expect(log.starts, 1);
      await advance(tester, clock, const Duration(seconds: 5));
      expect(
        log.starts,
        2,
      ); // the first retry, after 2 s (seen at the 5 s tick)
      await advance(tester, clock, const Duration(seconds: 5));
      expect(log.starts, 3); // 5 s later
      await advance(tester, clock, const Duration(seconds: 5));
      expect(log.starts, 3, reason: 'the next delay is 10 s');
      await advance(tester, clock, const Duration(seconds: 10));
      expect(log.starts, 4); // the fourth try works
      expect(c.state, RealtimeState.connected);
    });

    ctest('a connection closed by the server is made again', (tester) async {
      final reads = Reads(), log = LinkLog(), clock = Clock();
      final c = coordinator(reads, log, clock)..start();
      await tester.pump();
      expect(log.starts, 1);
      log.link!.onState(RealtimeState.offline);
      await advance(tester, clock, const Duration(seconds: 10));
      expect(log.starts, 2);
      expect(c.state, RealtimeState.connected);
    });

    ctest(
      'after a reconnect the link raises a hint and the screen reads again',
      (tester) async {
        final reads = Reads(), log = LinkLog(), clock = Clock();
        coordinator(reads, log, clock).start();
        await tester.pump();
        log.link!.onState(RealtimeState.connecting);
        log.link!.onState(RealtimeState.connected);
        log.link!.onHint('reconnected');
        await tester.pump(const Duration(milliseconds: 400));
        expect(reads.batches.single, {'reconnected'});
      },
    );

    ctest(
      'losing focus changes nothing; minimising pauses; coming back reconnects and reads at once',
      (tester) async {
        final reads = Reads(), log = LinkLog(), clock = Clock();
        final c = coordinator(reads, log, clock)..start();
        await tester.pump();
        final binding = tester.binding;

        binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await advance(tester, clock, const Duration(seconds: 65));
        expect(log.stops, 0, reason: 'still in front of the cashier');
        expect(c.paused, isFalse);
        expect(reads.batches, isNotEmpty);

        reads.batches.clear();
        binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        expect(c.paused, isTrue);
        expect(log.stops, 1);
        expect(c.statusLabel, 'Tạm dừng');
        await advance(tester, clock, const Duration(seconds: 120));
        expect(reads.batches, isEmpty, reason: 'no polling while minimised');
        expect(log.starts, 1);

        binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();
        await tester.pump();
        expect(c.paused, isFalse);
        expect(log.starts, 2);
        expect(reads.batches, hasLength(1), reason: 'read at once on return');
        expect(c.state, RealtimeState.connected);
      },
    );

    ctest(
      'a long gap between ticks is a wake from sleep: new connection, immediate read',
      (tester) async {
        final reads = Reads(), log = LinkLog(), clock = Clock();
        final c = coordinator(reads, log, clock)..start();
        await tester.pump();
        expect(log.starts, 1);
        // The machine sleeps for ten minutes: only one tick arrives, late.
        clock.now = clock.now.add(const Duration(minutes: 10));
        await tester.pump(const Duration(seconds: 5));
        await tester.pump();
        expect(c.wakes, 1);
        expect(log.stops, 1);
        expect(log.starts, 2);
        expect(reads.batches, hasLength(1));
      },
    );

    ctest(
      'only one read runs at a time; what arrives meanwhile is read once afterwards',
      (tester) async {
        final reads = Reads()..delay = const Duration(seconds: 2);
        final log = LinkLog(), clock = Clock();
        coordinator(reads, log, clock).start();
        await tester.pump();
        log.link!.onHint('A');
        await tester.pump(const Duration(milliseconds: 400)); // read 1 starts
        log.link!.onHint('B');
        await tester.pump(const Duration(milliseconds: 400));
        log.link!.onHint('C');
        await tester.pump(const Duration(milliseconds: 400));
        expect(reads.batches, hasLength(1), reason: 'no parallel read');
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(seconds: 3));
        expect(reads.batches, hasLength(2));
        expect(reads.batches[1], {'B', 'C'});
      },
    );

    ctest('a failed read is noted and does not stop anything', (tester) async {
      final reads = Reads()..fail = true;
      final log = LinkLog(), clock = Clock();
      final c = coordinator(reads, log, clock)..start();
      await tester.pump();
      log.link!.onHint('X');
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.lastRefreshFailed, isTrue);
      reads.fail = false;
      log.link!.onHint('Y');
      await tester.pump(const Duration(milliseconds: 400));
      expect(c.lastRefreshFailed, isFalse);
      expect(c.lastRefreshAt, isNotNull);
    });

    ctest('without a live link it still polls', (tester) async {
      final reads = Reads(), log = LinkLog(), clock = Clock();
      coordinator(reads, log, clock, withLink: false).start();
      await advance(tester, clock, const Duration(seconds: 46));
      expect(reads.batches.length, 3);
    });

    ctest('stopping ends the connection and every timer', (tester) async {
      final reads = Reads(), log = LinkLog(), clock = Clock();
      final c = coordinator(reads, log, clock)..start();
      await tester.pump();
      c.dispose();
      _live.remove(c);
      await advance(tester, clock, const Duration(minutes: 3));
      expect(reads.batches, isEmpty);
      expect(log.stops, 1);
    });
  });

  group('the Barista screen reads quietly', () {
    testWidgets(
      'a new ticket appears with the selection kept, and a failed read leaves the list alone',
      (tester) async {
        final kitchen = DemoKitchen();
        final kds = DesktopKdsController(
          source: DemoKdsSource(kitchen),
          actorName: 'Gia Bảo',
        );
        addTearDown(kds.dispose);
        await kds.load();
        final first = kds.tickets.first.id;
        kds.select(first);
        await tester.pump();
        final before = kds.tickets.length;

        kitchen.addOrder(
          orderCode: 'BK-9000',
          tableCode: 'S09',
          items: const [(name: 'Cà phê', quantity: 1, note: null)],
        );
        await kds.refreshLive({'ReceiveKitchenTicket'});
        expect(kds.tickets.length, before + 1);
        expect(kds.selectedId, first);
        expect(kds.loading, isFalse);
        expect(kds.error, isNull);

        kitchen.failLoads = 1;
        await kds.refreshLive(const {});
        expect(kds.tickets.length, before + 1, reason: 'kept on a failed read');
        expect(
          kds.error,
          isNull,
          reason: 'a background read never raises the error banner',
        );
      },
    );

    testWidgets('a background read does not run while a command is in flight', (
      tester,
    ) async {
      final kitchen = DemoKitchen();
      final kds = DesktopKdsController(
        source: DemoKdsSource(kitchen),
        actorName: 'Gia Bảo',
      );
      addTearDown(kds.dispose);
      await kds.load();
      kds.busy = true;
      kitchen.addOrder(
        orderCode: 'BK-9001',
        tableCode: null,
        items: const [(name: 'Trà', quantity: 1, note: null)],
      );
      final before = kds.tickets.length;
      await kds.refreshLive(const {});
      expect(kds.tickets.length, before);
    });
  });

  group('the Cashier screen follows hints without sending anything', () {
    Future<(CashierApi, LinkLog)> pump(
      WidgetTester tester, {
      CashierApi? api,
      RealtimeChannel? expectChannel,
      RecoveryJournal? journal,
    }) async {
      final log = LinkLog();
      final fake = api ?? CashierApi();
      await pumpCashier(
        tester,
        api: fake,
        payments: true,
        journal: journal,
        realtime: RealtimeSetup(
          link: (channel, branch) {
            if (expectChannel != null) expect(channel, expectChannel);
            expect(branch, 'branch-id');
            return log.factory;
          },
        ),
      );
      return (fake, log);
    }

    testWidgets('the cashier joins the POS group and shows a live chip', (
      tester,
    ) async {
      final (_, log) = await pump(tester, expectChannel: RealtimeChannel.pos);
      expect(log.starts, 1);
      expect(find.byKey(const Key('realtime-chip')), findsOneWidget);
      expect(find.textContaining('Trực tiếp'), findsOneWidget);
    });

    testWidgets(
      'a payment hint updates the open table and the selection stays',
      (tester) async {
        final (api, log) = await pump(tester);
        await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('cashier-tab-tables')));
        await settle(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        expect(find.byKey(const Key('payment-paid')), findsNothing);

        api.s1Paid = true; // paid at another counter
        api.s1Tendered = 100000;
        log.link!.onHint('PaymentSucceeded');
        await tester.pump(const Duration(milliseconds: 400));
        await settle(tester);
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
        expect(find.text('Bàn S01'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(api.writes, isEmpty);
      },
    );

    testWidgets(
      'the dashboard is read again only for a payment or bill request while the home screen shows',
      (tester) async {
        final (api, log) = await pump(tester);
        int collections() =>
            api.reads.where((r) => r.contains('reporting/collections')).length;
        final before = collections();
        log.link!.onHint('TicketStatusChanged');
        await tester.pump(const Duration(milliseconds: 400));
        await settle(tester);
        expect(
          collections(),
          before,
          reason: 'a ticket change does not reload the dashboard',
        );
        log.link!.onHint('PaymentSucceeded');
        await tester.pump(const Duration(milliseconds: 400));
        await settle(tester);
        expect(collections(), before + 1);
      },
    );

    testWidgets('a wake and a reconnect never replay a pending command', (
      tester,
    ) async {
      final api = CashierApi()..loseNextCashAnswer = true;
      final disk = MemoryJournalStore();
      final clockLog = LinkLog();
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        journal: RecoveryJournal(disk),
        realtime: RealtimeSetup(link: (_, _) => clockLog.factory),
      );
      await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-tab-tables')));
      await settle(tester);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await openPayMenu(tester);
      await tester.tap(find.byKey(const Key('cashier-collect-cash')));
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cash-received')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cash-confirm')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(api.cashPosts, hasLength(1));
      expect(find.byKey(const Key('payment-uncertain')), findsOneWidget);

      // The connection drops, comes back, and hints arrive: only reads happen.
      clockLog.link!.onState(RealtimeState.offline);
      await tester.pump(const Duration(seconds: 10));
      clockLog.link!.onState(RealtimeState.connected);
      clockLog.link!.onHint('reconnected');
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      await tester.pump(const Duration(seconds: 70));
      expect(api.cashPosts, hasLength(1), reason: 'no automatic resend');
      expect(find.byKey(const Key('payment-uncertain')), findsOneWidget);
      expect((await _onDisk(disk)), hasLength(1));
    });

    testWidgets(
      'offline: the chip says so and the screen keeps reading by poll',
      (tester) async {
        final log = LinkLog()..failStarts = 1000;
        final clock = Clock();
        final api = CashierApi();
        await pumpCashier(
          tester,
          api: api,
          realtime: RealtimeSetup(
            link: (_, _) => log.factory,
            now: () => clock.now,
          ),
        );
        expect(find.textContaining('Ngoại tuyến'), findsOneWidget);
        int sessionReads() =>
            api.reads.where((r) => r.contains('/qr/sessions')).length;
        final before = sessionReads();
        await advance(tester, clock, const Duration(seconds: 31));
        await settle(tester);
        expect(sessionReads(), greaterThan(before));
      },
    );

    testWidgets(
      'a hệ thống that ends the sign-in during a background read returns to sign-in',
      (tester) async {
        final api = CashierApi();
        final (_, log) = await pump(tester, api: api);
        api.unauthorizedSessions = true;
        log.link!.onHint('TicketStatusChanged');
        await tester.pump(const Duration(milliseconds: 400));
        await settle(tester);
        expect(find.byKey(const Key('login-submit')), findsOneWidget);
      },
    );
  });
}

Future<List<PendingCommand>> _onDisk(MemoryJournalStore disk) async {
  final j = RecoveryJournal(disk);
  await j.load();
  return j.entries;
}
