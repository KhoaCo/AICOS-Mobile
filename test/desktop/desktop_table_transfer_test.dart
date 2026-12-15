import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_order_main_test.dart' show openTables;

Future<void> _openTable(WidgetTester tester, String code) async {
  await openTables(tester);
  await tapTable(tester, Key('cashier-table-$code'));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> _openDialog(WidgetTester tester) async {
  await _tap(tester, 'cashier-table-actions');
  await _tap(tester, 'cashier-transfer');
  expect(find.byKey(const Key('transfer-dialog')), findsOneWidget);
}

/// Opens the dialog of S01, picks S03 and confirms.
Future<void> _move(WidgetTester tester) async {
  await _openDialog(tester);
  await _tap(tester, 'transfer-target-S03');
  await _tap(tester, 'transfer-confirm');
}

void main() {
  group('the button', () {
    testWidgets('is on a table with a session and not on a free one', (
      tester,
    ) async {
      await pumpCashier(tester, api: CashierApi()..addDineIn(code: 'ORD-1'));
      await _openTable(tester, 'S01');
      expect(find.byKey(const Key('cashier-table-actions')), findsOneWidget);
      await tapTable(tester, const Key('cashier-table-S03'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-table-actions')), findsNothing);
    });

    testWidgets('is off while the hệ thống holds the bill of the session', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..s1Locked = true;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _tap(tester, 'cashier-table-actions');
      expect(
        tester
            .widget<MenuItemButton>(
              find.descendant(
                of: find.byKey(const Key('cashier-transfer')),
                matching: find.byType(MenuItemButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(api.tableTransferPosts, isEmpty);
    });
  });

  group('choosing the table', () {
    testWidgets('lists only free tables of the branch, by area', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..secondArea = true;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _openDialog(tester);
      // S03 and T201 are free; S02 has guests, S04 is out of service, S01 is the table itself.
      expect(find.byKey(const Key('transfer-target-S03')), findsOneWidget);
      expect(find.byKey(const Key('transfer-target-T201')), findsOneWidget);
      expect(find.byKey(const Key('transfer-target-S02')), findsNothing);
      expect(find.byKey(const Key('transfer-target-S04')), findsNothing);
      expect(find.byKey(const Key('transfer-target-S01')), findsNothing);
      Finder inDialog(String text) => find.descendant(
        of: find.byKey(const Key('transfer-dialog')),
        matching: find.text(text),
      );
      expect(inDialog('Tầng trệt'), findsOneWidget);
      expect(inDialog('Tầng 2'), findsOneWidget);
      // Nothing is chosen, so nothing can be confirmed.
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('transfer-confirm')))
            .onPressed,
        isNull,
      );
      await _tap(tester, 'transfer-target-S03');
      expect(find.byKey(const Key('transfer-summary')), findsOneWidget);
      expect(find.text('Chuyển sang bàn S03'), findsOneWidget);
      // Going back writes nothing.
      await _tap(tester, 'transfer-close');
      expect(find.byKey(const Key('transfer-dialog')), findsNothing);
      expect(api.tableTransferPosts, isEmpty);
    });
  });

  group('moving the session', () {
    testWidgets('sends one request for the chosen table and shows the session '
        'at its new table', (tester) async {
      final api = CashierApi()..addDineIn(code: 'ORD-1');
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _move(tester);

      expect(api.tableTransferPosts, hasLength(1));
      final post = api.tableTransferPosts.single;
      expect(post.key, isNotEmpty);
      expect(post.session, 's1');
      expect(post.body, {
        'expectedTableId': 't1',
        'targetQrToken': 'token-S03',
      });
      expect(find.byKey(const Key('transfer-dialog')), findsNothing);
      expect(find.text('Đã chuyển sang bàn S03.'), findsOneWidget);
      // The table the session went to is the one on screen, with the session's bill; the old one is free.
      expect(find.byKey(const Key('table-bill-totals')), findsOneWidget);
      expect(find.text('Gọi thêm món'), findsOneWidget);
      await tapTable(tester, const Key('cashier-table-S01'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cashier-table-actions')), findsNothing);
      expect(find.text('Tạo đơn'), findsOneWidget);
    });

    testWidgets('a refusal says why and lets the cashier choose again', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..refuseNextTableTransferWith = 409;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _move(tester);

      expect(find.byKey(const Key('transfer-problem')), findsOneWidget);
      expect(
        find.textContaining('Bàn đích vừa có khách hoặc không nhận đơn'),
        findsOneWidget,
      );
      // Still choosing: nothing to verify, the move can be tried again.
      expect(find.byKey(const Key('transfer-verify')), findsNothing);
      expect(find.byKey(const Key('transfer-target-S03')), findsOneWidget);
      expect(api.s1TableId, 't1');
      await _tap(tester, 'transfer-target-S03');
      await _tap(tester, 'transfer-confirm');
      expect(api.tableTransferPosts, hasLength(2));
      // A new try is a new request.
      expect(
        api.tableTransferPosts.first.key,
        isNot(api.tableTransferPosts.last.key),
      );
      expect(find.byKey(const Key('transfer-dialog')), findsNothing);
      expect(api.s1TableId, 't3');
    });

    testWidgets('a lost answer is checked by sending the same request again, '
        'never a second move', (tester) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..dropNextTransferAnswer = true;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _move(tester);

      // The dialog now only offers to check; no table can be picked any more.
      expect(find.byKey(const Key('transfer-check-note')), findsOneWidget);
      expect(find.byKey(const Key('transfer-target-S03')), findsNothing);
      expect(find.byKey(const Key('transfer-confirm')), findsNothing);
      expect(find.text('Chưa xác minh chuyển bàn'), findsOneWidget);

      await _tap(tester, 'transfer-verify');
      expect(api.tableTransferPosts, hasLength(2));
      expect(api.tableTransferPosts.first.key, api.tableTransferPosts.last.key);
      expect(
        api.tableTransferPosts.first.body,
        api.tableTransferPosts.last.body,
      );
      expect(api.transferOps, hasLength(1));
      expect(find.byKey(const Key('transfer-dialog')), findsNothing);
      expect(find.text('Đã chuyển sang bàn S03.'), findsOneWidget);
    });

    testWidgets('closing the dialog on a lost answer keeps the check on the '
        'button', (tester) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..dropNextTransferAnswer = true;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _move(tester);
      await _tap(tester, 'transfer-close');
      // The menu button says a check is waiting, and the entry inside is the check, not a new move.
      expect(find.text('Thao tác bàn · cần xác minh'), findsOneWidget);
      await _tap(tester, 'cashier-table-actions');
      expect(find.text('Xác minh chuyển bàn'), findsOneWidget);
      expect(find.text('Chuyển bàn'), findsNothing);
      // Opening it again goes straight to the check.
      await _tap(tester, 'cashier-transfer');
      expect(find.byKey(const Key('transfer-check-note')), findsOneWidget);
      await _tap(tester, 'transfer-verify');
      expect(api.transferOps, hasLength(1));
      expect(find.byKey(const Key('transfer-dialog')), findsNothing);
    });

    testWidgets('a move the Bar has not confirmed is only checked until it '
        'is', (tester) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..transferSyncPending = true;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _move(tester);

      expect(find.text('Đang báo sang màn hình pha chế'), findsOneWidget);
      expect(find.byKey(const Key('transfer-dialog')), findsOneWidget);
      await _tap(tester, 'transfer-verify');
      // Still waiting: the same words, and no new request was sent.
      expect(find.text('Đang báo sang màn hình pha chế'), findsOneWidget);
      expect(api.tableTransferPosts, hasLength(1));

      api.completeTransferSync();
      await _tap(tester, 'transfer-verify');
      expect(api.tableTransferPosts, hasLength(1));
      expect(find.byKey(const Key('transfer-dialog')), findsNothing);
      expect(find.text('Đã chuyển sang bàn S03.'), findsOneWidget);
    });

    testWidgets('says so when the hệ thống has not turned the transfer on', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..durableTransfer = false;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _move(tester);
      expect(find.byKey(const Key('transfer-problem')), findsOneWidget);
      expect(find.textContaining('chưa bật chuyển bàn'), findsOneWidget);
      expect(api.tableTransferPosts, isEmpty);
      expect(api.s1TableId, 't1');
    });
  });

  group('the history of a table', () {
    testWidgets('lists the moves with who made them', (tester) async {
      final api = CashierApi()..addDineIn(code: 'ORD-1');
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _openDialog(tester);
      await _tap(tester, 'transfer-history');
      expect(find.byKey(const Key('transfer-history-empty')), findsOneWidget);
      await _tap(tester, 'transfer-history-close');
      await _tap(tester, 'transfer-target-S03');
      await _tap(tester, 'transfer-confirm');

      // The session is at S03 now; its history shows the move.
      await _openDialog(tester);
      await _tap(tester, 'transfer-history');
      expect(find.text('S01 → S03'), findsOneWidget);
      expect(find.text('Đã báo xong'), findsOneWidget);
    });

    testWidgets('a move still waiting can be checked from the list', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn(code: 'ORD-1')
        ..transferSyncPending = true;
      await pumpCashier(tester, api: api);
      await _openTable(tester, 'S01');
      await _move(tester);
      // Leave the check, look at the list instead.
      await _tap(tester, 'transfer-close');
      await _openTable(tester, 'S03');
      await _openDialog(tester);
      await _tap(tester, 'transfer-history');
      expect(find.byKey(const Key('transfer-check-op-1')), findsOneWidget);
      await _tap(tester, 'transfer-check-op-1');
      expect(
        find.textContaining('vẫn đang báo sang màn hình pha chế'),
        findsOneWidget,
      );

      api.completeTransferSync();
      await _tap(tester, 'transfer-check-op-1');
      expect(find.text('Đã báo xong'), findsOneWidget);
      expect(find.byKey(const Key('transfer-check-op-1')), findsNothing);
    });
  });
}
