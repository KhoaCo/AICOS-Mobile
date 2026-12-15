import 'dart:convert';
import 'dart:io';

import 'package:aicos_mobile/desktop/recovery_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';

PendingCommand cmd({
  String key = 'key-1',
  String actor = 'user-id',
  String branch = 'branch-id',
  PendingKind kind = PendingKind.cash,
}) => PendingCommand(
  kind: kind,
  actorId: actor,
  branchId: branch,
  subjectId: 's1',
  label: 'Thu tiền mặt bàn S01, 90.000đ',
  path: '/api/v1/payments/bills/bill-s1/payments/cash',
  key: key,
  body: {'sessionId': 's1', 'amountTendered': 100000},
  fingerprint: 'f' * 64,
);

/// What a new process would find on the disk (the journal is read, not trusted from memory).
Future<List<PendingCommand>> onDisk(MemoryJournalStore disk) async {
  final journal = RecoveryJournal(disk);
  await journal.load();
  return journal.entries;
}

/// The app is closed and opened again: the same Backend, the same "disk", a new process (a new journal read from that disk).
Future<void> restart(
  WidgetTester tester,
  CashierApi api,
  MemoryJournalStore disk, {
  bool payments = true,
}) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await pumpCashier(
    tester,
    api: api,
    payments: payments,
    journal: RecoveryJournal(disk),
  );
}

Future<void> openTable(WidgetTester tester, String code) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
  await tapTable(tester, Key('cashier-table-$code'));
  await settle(tester);
}

Future<void> collectCash(WidgetTester tester) async {
  await openTable(tester, 'S01');
  await openPayMenu(tester);
  await tester.tap(find.byKey(const Key('cashier-collect-cash')));
  await settle(tester);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('cash-received')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cash-confirm')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> tapBanner(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('journal', () {
    test(
      'a written command is read back after a "restart", with no secrets in it',
      () async {
        final disk = MemoryJournalStore();
        final first = RecoveryJournal(disk);
        await first.load();
        await first.add(cmd());
        expect(first.entries, hasLength(1));
        // A new process reads the disk.
        final second = RecoveryJournal(disk);
        await second.load();
        final entry = second.entries.single;
        expect(entry.key, 'key-1');
        expect(entry.body['amountTendered'], 100000);
        expect(
          second.isLive(entry),
          isFalse,
          reason: 'found on disk, not made by this run',
        );
        expect(disk.text, isNot(contains('access')));
        expect(disk.text, isNot(contains('password')));
      },
    );

    test(
      'entries belong to a person and a branch; others are kept, counted and not offered',
      () async {
        final disk = MemoryJournalStore();
        final journal = RecoveryJournal(disk);
        await journal.load();
        await journal.add(cmd(key: 'a'));
        await journal.add(cmd(key: 'b', actor: 'someone-else'));
        await journal.add(cmd(key: 'c', branch: 'other-branch'));
        expect(journal.forActor('user-id', 'branch-id').map((e) => e.key), [
          'a',
        ]);
        expect(journal.otherCount('user-id', 'branch-id'), 2);
        expect(journal.entries, hasLength(3));
      },
    );

    test('a removed entry is gone from the disk too', () async {
      final disk = MemoryJournalStore();
      final journal = RecoveryJournal(disk);
      await journal.load();
      await journal.add(cmd());
      await journal.remove('key-1');
      final again = RecoveryJournal(disk);
      await again.load();
      expect(again.entries, isEmpty);
    });

    test(
      'a command that cannot be written down is refused, so it can never be sent',
      () async {
        final disk = MemoryJournalStore()..failWrites = true;
        final journal = RecoveryJournal(disk);
        await journal.load();
        await expectLater(
          journal.add(cmd()),
          throwsA(isA<JournalWriteException>()),
        );
        expect(journal.entries, isEmpty);
      },
    );

    test('damaged text is set aside and reported, never trusted', () async {
      for (final damaged in [
        'not json at all',
        '{"version":1,"sum":"00000000","entries":[]}',
        '{"version":2,"sum":"x","entries":[]}',
      ]) {
        final disk = MemoryJournalStore(damaged);
        final journal = RecoveryJournal(disk);
        await journal.load();
        expect(journal.corrupt, isTrue, reason: damaged);
        expect(journal.entries, isEmpty);
        expect(disk.quarantined, damaged);
      }
    });

    test(
      'a truncated file (a crash while writing by hand) is detected by its checksum',
      () async {
        final disk = MemoryJournalStore();
        final journal = RecoveryJournal(disk);
        await journal.load();
        await journal.add(cmd());
        final text = disk.text!;
        final broken = MemoryJournalStore(
          text.replaceFirst('100000', '999999'),
        );
        final again = RecoveryJournal(broken);
        await again.load();
        expect(again.corrupt, isTrue);
      },
    );

    test(
      'the file store writes atomically, leaves no temp file, and quarantines a bad file',
      () async {
        final dir = await Directory.systemTemp.createTemp('aicos-journal-');
        addTearDown(() => dir.delete(recursive: true));
        final path =
            '${dir.path}${Platform.pathSeparator}sub${Platform.pathSeparator}pending.json';
        final store = FileJournalStore(path);
        final journal = RecoveryJournal(store);
        await journal.load();
        await journal.add(cmd());
        expect(File(path).existsSync(), isTrue);
        expect(File('$path.tmp').existsSync(), isFalse);
        expect(
          jsonDecode(File(path).readAsStringSync())['entries'],
          hasLength(1),
        );

        final reopened = RecoveryJournal(FileJournalStore(path));
        await reopened.load();
        expect(reopened.entries.single.key, 'key-1');

        File(path).writeAsStringSync('garbage');
        final bad = RecoveryJournal(FileJournalStore(path));
        await bad.load();
        expect(bad.corrupt, isTrue);
        expect(File(path).existsSync(), isFalse);
        expect(
          Directory(
            File(path).parent.path,
          ).listSync().any((f) => f.path.contains('.corrupt-')),
          isTrue,
        );
      },
    );
  });

  group('cash across a restart', () {
    testWidgets(
      'a lost answer is written down first; after a restart nothing is sent, and "check" settles it from the hệ thống',
      (tester) async {
        final api = CashierApi()..loseNextCashAnswer = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await collectCash(tester);
        expect(find.byKey(const Key('payment-uncertain')), findsOneWidget);
        expect(api.cashPosts, hasLength(1));
        // The request is on disk, with its key.
        final key = api.cashPosts.single.key!;
        expect(disk.text, contains(key));
        expect(disk.text, isNot(contains('test-access')));

        await restart(tester, api, disk);
        // Opening the app sent nothing.
        expect(api.cashPosts, hasLength(1));
        expect(find.byKey(const Key('recovery-banner')), findsOneWidget);
        expect(find.textContaining('Thu tiền mặt bàn S01'), findsWidgets);

        await tapBanner(tester, 'recovery-check-0');
        // The Backend says it is paid: settled without a second command.
        expect(api.cashPosts, hasLength(1));
        expect(find.byKey(const Key('recovery-check-0')), findsNothing);
        expect(disk.text, isNot(contains(key)));
        await openTable(tester, 'S01');
        expect(find.byKey(const Key('payment-paid')), findsOneWidget);
      },
    );

    testWidgets(
      'a request that never reached the hệ thống is resent verbatim after a restart: same key, same body, money recorded once',
      (tester) async {
        final api = CashierApi()..dropNextCashBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await collectCash(tester);
        expect(api.s1Paid, isFalse);

        await restart(tester, api, disk);
        await tapBanner(tester, 'recovery-check-0');
        expect(find.textContaining('chưa thấy giao dịch'), findsOneWidget);
        expect(api.cashPosts, hasLength(1));

        await tapBanner(tester, 'recovery-resend-0');
        expect(api.cashPosts, hasLength(2));
        expect(api.cashPosts[1].key, api.cashPosts[0].key);
        expect(api.cashPosts[1].body, api.cashPosts[0].body);
        expect(api.s1Paid, isTrue);
        expect(find.byKey(const Key('recovery-check-0')), findsNothing);
        expect((await onDisk(disk)), isEmpty);
      },
    );

    testWidgets(
      'if the bill changed meanwhile the old request cannot be resent, only dropped after a confirmation',
      (tester) async {
        final api = CashierApi()..dropNextCashBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await collectCash(tester);
        api.billVersion = 1; // a new order arrived while the app was closed

        await restart(tester, api, disk);
        await tapBanner(tester, 'recovery-check-0');
        expect(
          find.textContaining('Yêu cầu cũ không còn dùng được'),
          findsWidgets,
        );
        expect(find.byKey(const Key('recovery-resend-0')), findsNothing);

        await tapBanner(tester, 'recovery-discard-0');
        expect(find.text('Bỏ yêu cầu chưa xác minh?'), findsOneWidget);
        // Backing out keeps it.
        await tester.tap(find.text('Quay lại'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('recovery-banner')), findsOneWidget);

        await tapBanner(tester, 'recovery-discard-0');
        await tester.tap(find.byKey(const Key('recovery-discard-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('recovery-check-0')), findsNothing);
        expect((await onDisk(disk)), isEmpty);
        expect(api.cashPosts, hasLength(1));
      },
    );

    testWidgets('a cash command that cannot be written down is not sent', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore()..failWrites = true;
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        journal: RecoveryJournal(disk),
      );
      await collectCash(tester);
      expect(api.cashPosts, isEmpty);
      expect(find.textContaining('Không ghi được sổ khôi phục'), findsWidgets);
      expect(api.s1Paid, isFalse);
    });

    testWidgets(
      'a definite refusal removes the entry; an ended sign-in keeps it',
      (tester) async {
        final refused = CashierApi()..refuseNextCashWith = 409;
        final diskA = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: refused,
          payments: true,
          journal: RecoveryJournal(diskA),
        );
        await collectCash(tester);
        expect((await onDisk(diskA)), isEmpty);
        await tester.pumpWidget(const SizedBox());

        final expired = CashierApi()..refuseNextCashWith = 401;
        final diskB = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: expired,
          payments: true,
          journal: RecoveryJournal(diskB),
        );
        await collectCash(tester);
        expect(find.byKey(const Key('login-submit')), findsOneWidget);
        // Whether the money was recorded is unknown, so the request is still on disk for the next sign-in.
        final left = RecoveryJournal(diskB);
        await left.load();
        expect(left.entries, hasLength(1));
      },
    );
  });

  group('orders across a restart', () {
    Future<void> startOrderAt(WidgetTester tester, String table) async {
      await openTable(tester, table);
      await tester.tap(find.byKey(const Key('cashier-start-order')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('pos-product-prod-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('order-send')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gửi đơn'));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'a lost order is on disk; after a restart it is listed, resent verbatim on request, and saved once',
      (tester) async {
        final api = CashierApi()..loseNextOrderAnswer = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await startOrderAt(tester, 'S03');
        expect(api.orders, hasLength(1)); // the Backend did save it
        expect(disk.text, contains('Gọi món bàn S03'));
        // The table's QR token is not written to disk.
        expect(disk.text, isNot(contains('token-S03')));

        await restart(tester, api, disk);
        expect(api.orderPosts, hasLength(1));
        expect(find.byKey(const Key('recovery-banner')), findsOneWidget);

        // A new order for the same table is refused while this one is unsettled.
        await openTable(tester, 'S03');
        await tester.tap(find.byKey(const Key('cashier-start-order')));
        await tester.pumpAndSettle();
        expect(find.textContaining('còn đơn chưa xác minh'), findsOneWidget);
        expect(api.orderPosts, hasLength(1));

        await tapBanner(tester, 'recovery-resend-0');
        expect(api.orderPosts, hasLength(2));
        expect(api.orderPosts[1].key, api.orderPosts[0].key);
        expect(
          api.orderPosts[1].body['items'],
          api.orderPosts[0].body['items'],
        );
        expect(api.orderPosts[1].body['tableNumber'], 'S03');
        expect(api.orders, hasLength(1)); // still one order
        expect(find.byKey(const Key('recovery-check-0')), findsNothing);
        expect((await onDisk(disk)), isEmpty);
      },
    );

    testWidgets(
      '"check" of an order explains that only the table\'s bill can tell, and can open it',
      (tester) async {
        final api = CashierApi()..dropNextOrderBeforeApply = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await startOrderAt(tester, 'S03');
        await restart(tester, api, disk);
        await tapBanner(tester, 'recovery-check-0');
        expect(find.textContaining('không tra được đơn'), findsOneWidget);
        await tapBanner(tester, 'recovery-open-table-0');
        expect(find.text('Bàn S03'), findsOneWidget);
        expect(api.orderPosts, hasLength(1));
      },
    );

    testWidgets('an order that cannot be written down is not sent', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore()..failWrites = true;
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        journal: RecoveryJournal(disk),
      );
      await startOrderAt(tester, 'S03');
      expect(api.orderPosts, isEmpty);
      expect(find.textContaining('Không ghi được sổ khôi phục'), findsWidgets);
    });
  });

  group('shift across a restart', () {
    testWidgets(
      'a lost "open shift" survives a restart; "check" finds the open shift and settles it with no second request',
      (tester) async {
        final api = CashierApi()
          ..hasOpenShift = false
          ..loseNextShiftAnswer = true;
        final disk = MemoryJournalStore();
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await tester.tap(find.byKey(const Key('shift-open')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('shift-cash')), '100000');
        await tester.pump();
        await tester.tap(find.byKey(const Key('shift-confirm')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('shift-retry')), findsOneWidget);

        await restart(tester, api, disk);
        expect(api.shiftPosts, hasLength(1));
        expect(find.byKey(const Key('recovery-banner')), findsOneWidget);
        // No new "open" can be started while the old one is unsettled.
        expect(find.byKey(const Key('shift-open')), findsNothing);
        await tapBanner(tester, 'recovery-check-0');
        expect(api.shiftPosts, hasLength(1));
        expect(find.byKey(const Key('recovery-check-0')), findsNothing);
        expect((await onDisk(disk)), isEmpty);
      },
    );

    testWidgets('a "close shift" that never arrived is resent verbatim', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore();
      // The close request is recorded by the fake but its answer is lost, and the shift stays open on the Backend.
      await pumpCashier(
        tester,
        api: api,
        payments: true,
        journal: RecoveryJournal(disk),
      );
      api.loseNextShiftAnswer = true;
      await tester.tap(find.byKey(const Key('shift-close')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('shift-cash')), '125000');
      await tester.pump();
      await tester.tap(find.byKey(const Key('shift-confirm')));
      await settle(tester);
      await tester.pumpAndSettle();
      // Put the Backend back as if the request had never arrived.
      api
        ..hasOpenShift = true
        ..hasClosedShift = false;

      await restart(tester, api, disk);
      await tapBanner(tester, 'recovery-check-0');
      expect(find.textContaining('chưa thấy ca được kết'), findsOneWidget);
      await tapBanner(tester, 'recovery-resend-0');
      expect(api.shiftPosts, hasLength(2));
      expect(api.shiftPosts[1].key, api.shiftPosts[0].key);
      expect(api.shiftPosts[1].body, api.shiftPosts[0].body);
      expect((await onDisk(disk)), isEmpty);
    });
  });

  group('other cases on start-up', () {
    testWidgets('entries of another staff member are kept and only counted', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore();
      final seed = RecoveryJournal(disk);
      await seed.load();
      await seed.add(cmd(key: 'theirs', actor: 'someone-else'));
      await restart(tester, api, disk);
      expect(find.byKey(const Key('recovery-other')), findsOneWidget);
      expect(find.byKey(const Key('recovery-check-0')), findsNothing);
      expect(api.writes, isEmpty);
      expect((await onDisk(disk)), hasLength(1));
    });

    testWidgets('an unreadable journal is reported, and nothing is guessed', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore('}{ broken');
      await restart(tester, api, disk);
      expect(find.byKey(const Key('recovery-corrupt')), findsOneWidget);
      expect(api.writes, isEmpty);
    });

    testWidgets('opening the app with pending entries never sends a request', (
      tester,
    ) async {
      final api = CashierApi();
      final disk = MemoryJournalStore();
      final seed = RecoveryJournal(disk);
      await seed.load();
      await seed.add(cmd());
      await restart(tester, api, disk);
      await tester.pump(const Duration(seconds: 5));
      expect(api.writes, isEmpty);
      expect(find.byKey(const Key('recovery-banner')), findsOneWidget);
    });

    for (final entry in {
      '640x480': const Size(640, 480),
      '1024x768': const Size(1024, 768),
    }.entries) {
      testWidgets('the recovery list fits at ${entry.key} @1.6x', (
        tester,
      ) async {
        final api = CashierApi();
        final disk = MemoryJournalStore();
        final seed = RecoveryJournal(disk);
        await seed.load();
        await seed.add(cmd());
        await seed.add(cmd(key: 'k2', kind: PendingKind.order));
        await pumpCashier(
          tester,
          api: api,
          payments: true,
          journal: RecoveryJournal(disk),
          size: entry.value,
          textScale: 1.6,
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('recovery-banner')), findsOneWidget);
      });
    }
  });
}
