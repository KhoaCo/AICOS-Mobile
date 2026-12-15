import 'dart:io';

import 'package:aicos_mobile/desktop/desktop_settings_info.dart';
import 'package:aicos_mobile/desktop/realtime/realtime_link.dart';
import 'package:aicos_mobile/desktop/receipts/desktop_receipt_printer.dart';
import 'package:aicos_mobile/widgets/desktop/settings_card.dart';
import 'package:aicos_mobile/desktop/recovery_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_receipt_test.dart' show RecordingPrinter;
import 'desktop_recovery_test.dart' show cmd;
import 'desktop_realtime_test.dart' show Clock, LinkLog, advance;
import 'desktop_test_helpers.dart' show windowSizes;

Future<void> openSettings(WidgetTester tester) async {
  final tab = find.byKey(const Key('cashier-tab-settings'));
  await tester.ensureVisible(tab);
  await tester.pump();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

String shown(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  group('what the build knows about itself', () {
    test('the version constant equals the version of pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final declared = RegExp(
        r'^version:\s*(\S+)',
        multiLine: true,
      ).firstMatch(pubspec)!.group(1);
      expect(DesktopSettingsInfo.appVersion, declared);
    });

    test('the server is shown as scheme, host and port, and nothing else', () {
      expect(
        DesktopSettingsInfo.serverLabel(
          () => Uri.parse('http://10.0.0.5:8081'),
        ),
        'http://10.0.0.5:8081',
      );
      expect(
        DesktopSettingsInfo.serverLabel(
          () => Uri.parse('https://api.example.vn/'),
        ),
        'https://api.example.vn',
      );
    });

    test('a broken gateway setting is reported, never guessed at', () {
      expect(
        DesktopSettingsInfo.serverLabel(() => throw const FormatException('x')),
        'Chưa cấu hình URL API Gateway',
      );
    });
  });

  group('the Settings section', () {
    testWidgets('is a sidebar item and opens without asking the hệ thống', (
      tester,
    ) async {
      final (api, _) = await pumpCashier(tester);
      final reads = api.reads.length;
      await openSettings(tester);
      expect(find.text('Tài khoản'), findsOneWidget);
      expect(find.text('Kết nối'), findsOneWidget);
      expect(find.text('Ứng dụng'), findsOneWidget);
      expect(api.reads.length, reads, reason: 'only facts the app has');
      expect(api.writes, isEmpty);
    });

    testWidgets('names the person, the role, the branch and the workspaces', (
      tester,
    ) async {
      final (_, session) = await pumpCashier(tester);
      await openSettings(tester);
      final user = session.user!;
      expect(find.text(user.name), findsWidgets);
      expect(find.text(user.roleLabel), findsWidgets);
      expect(find.text(user.branchName), findsWidgets);
      expect(find.text('Thu ngân'), findsWidgets);
    });

    testWidgets('says the data is real, and where it comes from', (
      tester,
    ) async {
      await pumpCashier(tester);
      await openSettings(tester);
      expect(find.textContaining('Máy chủ thật'), findsOneWidget);
      expect(find.textContaining('Demo)'), findsOneWidget);
      final info = DesktopSettingsInfo.fromBuild();
      expect(shown(tester, 'settings-server'), info.server);
      expect(shown(tester, 'settings-tenant'), info.tenantCode);
      expect(info.server, startsWith('http'));
    });

    testWidgets('shows the app version', (tester) async {
      await pumpCashier(tester);
      await openSettings(tester);
      expect(shown(tester, 'settings-version'), DesktopSettingsInfo.appVersion);
    });

    testWidgets('shows no secret: no token, password or key is on it', (
      tester,
    ) async {
      await pumpCashier(tester);
      await openSettings(tester);
      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => (t.data ?? '').toLowerCase())
          .join(' | ');
      expect(texts, isNot(contains('bearer')));
      expect(texts, isNot(contains('token')));
      expect(texts, isNot(contains('secret')));
    });

    group('connection', () {
      testWidgets('without a live link it says it is not used', (tester) async {
        await pumpCashier(tester);
        await openSettings(tester);
        expect(shown(tester, 'settings-realtime'), 'Không dùng');
        expect(shown(tester, 'settings-last-read'), 'Chưa có');
        expect(find.byKey(const Key('settings-read-failed')), findsNothing);
      });

      testWidgets('with a live link it says it is live', (tester) async {
        final log = LinkLog();
        await pumpCashier(
          tester,
          realtime: RealtimeSetup(link: (_, _) => log.factory),
        );
        await openSettings(tester);
        expect(shown(tester, 'settings-realtime'), 'Trực tiếp');
      });

      testWidgets('after a read it shows the time of that read', (
        tester,
      ) async {
        final clock = Clock();
        final log = LinkLog();
        await pumpCashier(
          tester,
          realtime: RealtimeSetup(
            now: () => clock.now,
            link: (_, _) => log.factory,
          ),
        );
        await advance(tester, clock, const Duration(seconds: 70));
        await openSettings(tester);
        expect(shown(tester, 'settings-last-read'), startsWith('02/12/2026'));
      });
    });

    group('printer', () {
      testWidgets('with no adapter it says nothing is sent to print', (
        tester,
      ) async {
        await pumpCashier(tester);
        await openSettings(tester);
        expect(shown(tester, 'settings-printer'), 'Chưa có máy in');
        expect(shown(tester, 'settings-printer-note'), contains('xem trước'));
      });

      testWidgets('with an adapter it names it and never promises paper', (
        tester,
      ) async {
        await pumpCashier(
          tester,
          receiptPrinter: RecordingPrinter(PrintOutcome.handedOff),
        );
        await openSettings(tester);
        expect(shown(tester, 'settings-printer'), 'Máy in thử');
        final note = shown(tester, 'settings-printer-note');
        expect(note, contains('không chứng minh giấy đã ra'));
        expect(note, isNot(contains('xem trước')));
      });
    });

    group('money features', () {
      testWidgets('off: says collecting and shifts are locked', (tester) async {
        await pumpCashier(tester);
        await openSettings(tester);
        expect(shown(tester, 'settings-payments'), startsWith('Tắt'));
        expect(find.byKey(const Key('settings-payments-note')), findsOneWidget);
      });

      testWidgets('on: says so and drops the warning', (tester) async {
        await pumpCashier(tester, payments: true);
        await openSettings(tester);
        expect(shown(tester, 'settings-payments'), 'Bật');
        expect(find.byKey(const Key('settings-payments-note')), findsNothing);
      });
    });

    group('requests waiting for a check', () {
      testWidgets('none: says none', (tester) async {
        await pumpCashier(tester, payments: true);
        await openSettings(tester);
        expect(shown(tester, 'settings-pending'), 'Không có');
      });

      testWidgets('counts what the journal holds for this person', (
        tester,
      ) async {
        final disk = MemoryJournalStore();
        final seed = RecoveryJournal(disk);
        await seed.load();
        await seed.add(cmd());
        await seed.add(cmd(key: 'k2', kind: PendingKind.order));
        // An entry of someone else is not this person's to settle.
        await seed.add(cmd(key: 'k3', actor: 'someone-else'));
        final (api, _) = await pumpCashier(
          tester,
          payments: true,
          journal: RecoveryJournal(disk),
        );
        await openSettings(tester);
        expect(shown(tester, 'settings-pending'), '2 yêu cầu');
        expect(api.writes, isEmpty, reason: 'looking never sends');
      });
    });

    group('sign out', () {
      testWidgets('asks first, and staying keeps the session', (tester) async {
        final (_, session) = await pumpCashier(tester);
        await openSettings(tester);
        final button = find.byKey(const Key('settings-sign-out'));
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.text('Đăng xuất?'), findsOneWidget);
        await tester.tap(find.text('Ở lại'));
        await tester.pumpAndSettle();
        expect(session.signedIn, isTrue);
      });

      testWidgets('confirming signs out', (tester) async {
        final (_, session) = await pumpCashier(tester);
        await openSettings(tester);
        final button = find.byKey(const Key('settings-sign-out'));
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Đăng xuất'));
        await tester.pumpAndSettle();
        expect(session.signedIn, isFalse);
      });
    });

    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.3, 1.6]) {
        testWidgets('fits at ${entry.key} with text x$scale', (tester) async {
          await pumpCashierAt(tester, entry.value, scale);
          await openSettings(tester);
          expect(tester.takeException(), isNull);
          // Every card can be reached by scrolling, and the last one is the app version.
          final version = find.byKey(const Key('settings-version'));
          await tester.ensureVisible(version);
          await tester.pump();
          expect(version, findsOneWidget);
          final button = find.byKey(const Key('settings-sign-out'));
          await tester.ensureVisible(button);
          await tester.pump();
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final entry in windowSizes.entries) {
      testWidgets('no card is wider than the window at ${entry.key}', (
        tester,
      ) async {
        await pumpCashierAt(tester, entry.value, 1.0);
        await openSettings(tester);
        final cards = find.byType(SettingsCard);
        expect(cards, findsNWidgets(4));
        for (final card in cards.evaluate()) {
          final box = card.renderObject! as RenderBox;
          expect(box.size.width, lessThanOrEqualTo(entry.value.width));
        }
      });
    }

    testWidgets('a resize keeps the section', (tester) async {
      await pumpCashier(tester, size: const Size(1366, 768));
      await openSettings(tester);
      tester.view.physicalSize = const Size(800, 600);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-version')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
