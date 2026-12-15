import 'package:aicos_mobile/utils/display_formatters.dart' show hourMinute;
import 'package:aicos_mobile/widgets/desktop/desktop_state_views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show windowSizes;

Future<void> openSales(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-order')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-order')));
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> pickTable(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(const Key('sales-table')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await settle(tester);
  await tester.pumpAndSettle();
}

String subtitle(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('order-subtitle'))).data!;

void main() {
  group('the page and its table bar', () {
    testWidgets(
      'the title, the reminder about payment, the table selector and the three ways to start are there',
      (tester) async {
        await pumpCashier(tester);
        await openSales(tester);
        expect(find.byKey(const Key('sales-title')), findsOneWidget);
        expect(find.byKey(const Key('sales-note')), findsOneWidget);
        expect(find.byKey(const Key('sales-table')), findsOneWidget);
        expect(find.byKey(const Key('sales-mode-new')), findsOneWidget);
        expect(find.byKey(const Key('sales-mode-more')), findsOneWidget);
        expect(find.byKey(const Key('sales-mode-takeaway')), findsOneWidget);
        expect(find.text('Đơn hàng của phiên bàn'), findsOneWidget);
        expect(subtitle(tester), 'Chưa chọn bàn');
      },
    );

    testWidgets(
      'the page has its own header: no greeting, and the controls stay in it',
      (tester) async {
        await pumpCashier(tester, size: const Size(1920, 1080));
        await openSales(tester);
        expect(find.byKey(const Key('cashier-greeting')), findsNothing);
        final title = tester.getRect(find.byKey(const Key('sales-title')));
        final refresh = tester.getRect(
          find.byKey(const Key('cashier-refresh')),
        );
        final bell = tester.getRect(find.byKey(const Key('cashier-bell')));
        expect((refresh.center.dy - title.center.dy).abs(), lessThan(30));
        expect((bell.center.dy - title.center.dy).abs(), lessThan(30));
        expect(refresh.left, greaterThan(title.right));
      },
    );

    testWidgets('the ways to start sit above the menu, in its column', (
      tester,
    ) async {
      await pumpCashier(tester, size: const Size(1920, 1080));
      await openSales(tester);
      final table = tester.getRect(find.byKey(const Key('sales-table')));
      final tile = tester.getRect(find.byKey(const Key('sales-mode-new')));
      final search = tester.getRect(find.byType(TextField).first);
      final cart = tester.getRect(find.text('Đơn hàng của phiên bàn'));
      expect(tile.top, greaterThan(table.bottom));
      expect(tile.bottom, lessThan(search.top));
      // They end where the menu column ends, before the order on the right.
      final last = tester.getRect(find.byKey(const Key('sales-mode-takeaway')));
      expect(last.right, lessThan(cart.left));
    });

    testWidgets('the chosen category is the dark pill', (tester) async {
      await pumpCashier(tester, size: const Size(1920, 1080));
      await openSales(tester);
      final all = tester.widget<ChoiceChip>(
        find.byKey(const Key('pos-category-all')),
      );
      expect(all.selected, isTrue);
      expect(all.showCheckmark, isFalse);
      expect(
        find.text('Tìm món (ví dụ: Latte, Matcha, Bánh...)'),
        findsOneWidget,
      );
    });

    testWidgets('an empty table: a new session will be opened', (tester) async {
      await pumpCashier(tester);
      await openSales(tester);
      await pickTable(tester, 'S03');
      expect(subtitle(tester), 'Bàn S03 · Phiên mới');
      expect(find.text('Bàn trống: sẽ mở phiên mới'), findsOneWidget);
      expect(find.byKey(const Key('sales-session')), findsNothing);
    });

    testWidgets(
      'a table with guests shows its session: number, opening time and duration',
      (tester) async {
        await pumpCashier(tester);
        await openSales(tester);
        await pickTable(tester, 'S01 · đang có khách');
        expect(subtitle(tester), startsWith('Bàn S01 · Phiên #'));
        expect(find.text('Phiên đang mở'), findsOneWidget);
        expect(find.byKey(const Key('sales-session')), findsOneWidget);
        expect(find.textContaining('Thời gian: '), findsOneWidget);
      },
    );

    testWidgets('only tables that can take an order are offered', (
      tester,
    ) async {
      await pumpCashier(tester);
      await openSales(tester);
      await tester.tap(find.byKey(const Key('sales-table')));
      await tester.pumpAndSettle();
      expect(find.text('S03'), findsWidgets);
      expect(find.text('S04'), findsNothing); // out of service
    });

    testWidgets(
      'the takeaway tile switches to an order with a name and no table',
      (tester) async {
        await pumpCashier(tester);
        await openSales(tester);
        await tester.tap(find.byKey(const Key('sales-mode-takeaway')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(subtitle(tester), 'Đơn mang về · tên khách không bắt buộc');
        expect(find.byKey(const Key('takeaway-name')), findsOneWidget);
        expect(find.text('Mang về'), findsWidgets);
      },
    );

    testWidgets(
      'a table whose session has no live order left is offered as a new order, not as guests',
      (tester) async {
        await pumpCashier(tester, api: CashierApi()..s2Orders = 0);
        await openSales(tester);
        await pickTable(tester, 'S02');
        expect(find.text('Phiên không còn đơn'), findsOneWidget);
        expect(find.text('Phiên đang mở'), findsNothing);
        final newTile = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(const Key('sales-mode-new')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(newTile.color, isNot(Colors.transparent));
        // The table choice no longer says "đang có khách" for it.
        await tester.tap(find.byKey(const Key('sales-table')));
        await tester.pumpAndSettle();
        expect(find.text('S02 · đang có khách'), findsNothing);
        expect(find.text('S01 · đang có khách'), findsWidgets);
      },
    );

    testWidgets('moving to another table with lines in the cart asks first', (
      tester,
    ) async {
      await pumpCashier(tester);
      await openSales(tester);
      await pickTable(tester, 'S03');
      await tester.tap(find.byKey(const Key('pos-product-prod-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      await pickTable(tester, 'S01 · đang có khách');
      expect(find.text('Đổi bàn gọi món?'), findsOneWidget);
      await tester.tap(find.text('Giữ giỏ'));
      await tester.pumpAndSettle();
      expect(subtitle(tester), 'Bàn S03 · Phiên mới');
    });
  });

  group('the order of the session', () {
    testWidgets(
      'the orders already sent are listed with where each is in the Bar',
      (tester) async {
        final api = CashierApi()
          ..addDineIn(status: 'Confirmed')
          ..addDineIn(id: 'di-2', code: 'DI-002', status: 'Preparing')
          ..addDineIn(id: 'di-3', code: 'DI-003')
          ..addDineIn(id: 'di-4', code: 'DI-004', delivered: true);
        await pumpCashier(tester, api: api);
        await openSales(tester);
        await pickTable(tester, 'S01 · đang có khách');
        expect(find.byKey(const Key('sent-orders')), findsOneWidget);
        // The newest order is shown first (DI-004: served).
        expect(find.text('Đơn DI-004'), findsOneWidget);
        Finder statusChip(String label) => find.descendant(
          of: find.byKey(const Key('sent-order-steps')),
          matching: find.byWidgetPredicate(
            (w) => w is DesktopChip && w.text == label,
          ),
        );
        expect(statusChip('Đã phục vụ'), findsOneWidget);
        for (final (code, label) in [
          ('DI-003', 'Đã hoàn tất'),
          ('DI-002', 'Đang pha chế'),
          ('DI-001', 'Đã gửi Barista'),
        ]) {
          await tester.tap(find.byKey(const Key('sent-order-picker')));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Đơn #$code').last);
          await tester.pumpAndSettle();
          expect(
            statusChip(label),
            findsOneWidget,
            reason: '$code should show "$label"',
          );
        }
      },
    );

    testWidgets('a cancelled order shows as cancelled, without the steps', (
      tester,
    ) async {
      final api = CashierApi()..addDineIn(status: 'Cancelled');
      await pumpCashier(tester, api: api);
      await openSales(tester);
      await pickTable(tester, 'S01 · đang có khách');
      expect(find.byKey(const Key('sent-order-steps')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('sent-orders')),
          matching: find.text('Đã hủy'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a table without a session has no sent orders', (tester) async {
      await pumpCashier(tester, api: CashierApi()..addDineIn());
      await openSales(tester);
      await pickTable(tester, 'S03');
      expect(find.byKey(const Key('sent-orders')), findsNothing);
    });

    testWidgets(
      'the estimate can be printed only for a table with a bill; the plan is one tap away',
      (tester) async {
        await pumpCashier(tester);
        await openSales(tester);
        OutlinedButton button(String key) =>
            tester.widget<OutlinedButton>(find.byKey(Key(key)));
        await pickTable(tester, 'S03');
        await tester.ensureVisible(
          find.byKey(const Key('order-print-estimate')),
        );
        expect(button('order-print-estimate').onPressed, isNull);
        await pickTable(tester, 'S01 · đang có khách');
        await tester.ensureVisible(
          find.byKey(const Key('order-print-estimate')),
        );
        expect(button('order-print-estimate').onPressed, isNotNull);

        await tester.ensureVisible(find.byKey(const Key('order-back-tables')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('order-back-tables')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);
      },
    );
  });

  group('the progress of a sent order', () {
    Color? barColor(WidgetTester tester, String key) {
      final box = tester.widget<Container>(find.byKey(Key(key)));
      return box.color;
    }

    Future<void> open(WidgetTester tester, CashierApi api) async {
      await pumpCashier(tester, api: api);
      await openSales(tester);
      await pickTable(tester, 'S01 · đang có khách');
    }

    testWidgets('a served order has four filled steps, joined by filled bars, '
        'with the time of each step the hệ thống gave', (tester) async {
      await open(tester, CashierApi()..addDineIn(delivered: true));
      for (var i = 0; i < 4; i++) {
        expect(find.byKey(Key('step-$i')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(Key('step-$i')),
            matching: find.byIcon(Icons.check_circle),
          ),
          findsOneWidget,
        );
      }
      // sent, ready and served have a time; brewing has none
      expect(find.byKey(const Key('step-time-0')), findsOneWidget);
      expect(find.byKey(const Key('step-time-1')), findsNothing);
      expect(find.byKey(const Key('step-time-2')), findsOneWidget);
      expect(find.byKey(const Key('step-time-3')), findsOneWidget);
      for (final key in ['step-0-after', 'step-1-before', 'step-2-after']) {
        expect(barColor(tester, key), isNot(Colors.transparent), reason: key);
      }
      expect(barColor(tester, 'step-0-before'), Colors.transparent);
      expect(barColor(tester, 'step-3-after'), Colors.transparent);
    });

    testWidgets('each time is the hệ thống time of its step', (tester) async {
      final ready = DateTime.utc(2026, 12, 4, 3, 15);
      final served = DateTime.now();
      await open(
        tester,
        CashierApi()..addDineIn(delivered: true, readyAt: ready),
      );
      String time(int step) =>
          tester.widget<Text>(find.byKey(Key('step-time-$step'))).data!;
      expect(time(2), hourMinute(ready.toLocal()));
      expect(time(3), hourMinute(served));
      expect(time(0), hourMinute(served));
    });

    testWidgets('a brewing order is filled up to brewing: the bar after it is '
        'not, the later steps are empty and have no time', (tester) async {
      await open(tester, CashierApi()..addDineIn(status: 'Preparing'));
      expect(
        find.descendant(
          of: find.byKey(const Key('step-2')),
          matching: find.byIcon(Icons.radio_button_unchecked),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('step-time-0')), findsOneWidget);
      expect(find.byKey(const Key('step-time-2')), findsNothing);
      expect(find.byKey(const Key('step-time-3')), findsNothing);
      final filled = barColor(tester, 'step-0-after');
      expect(barColor(tester, 'step-1-before'), filled);
      expect(barColor(tester, 'step-1-after'), isNot(filled));
      expect(barColor(tester, 'step-2-before'), isNot(filled));
    });

    testWidgets('the order picker is in the header and reads "Đơn #code"', (
      tester,
    ) async {
      await open(tester, CashierApi()..addDineIn());
      expect(
        find.descendant(
          of: find.byKey(const Key('sent-order-picker')),
          matching: find.text('Đơn #DI-001'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byKey(const Key('sent-order-picker'))).bottom <
            tester.getRect(find.byKey(const Key('sent-orders'))).top,
        isTrue,
        reason: 'the picker is above the order, not inside it',
      );
    });
  });

  group('the totals of the session and editing a line', () {
    testWidgets(
      'the session shows subtotal, discount and total from its bill',
      (tester) async {
        await pumpCashier(tester, api: CashierApi()..addDineIn());
        await openSales(tester);
        await pickTable(tester, 'S01 · đang có khách');
        String text(String key) =>
            tester.widget<Text>(find.byKey(Key(key))).data!;
        expect(text('session-subtotal'), '90.000đ');
        expect(text('session-discount'), '0đ');
        expect(text('session-total'), '90.000đ');
        await tester.ensureVisible(
          find.byKey(const Key('session-discount-edit')),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('session-discount-edit')));
        await tester.pumpAndSettle();
        expect(find.text('Giảm giá · Bàn S01'), findsOneWidget);
      },
    );

    testWidgets('a discounted bill shows the discount and the lower total', (
      tester,
    ) async {
      final api = CashierApi()
        ..addDineIn()
        ..billDiscount = 20000;
      await pumpCashier(tester, api: api);
      await openSales(tester);
      await pickTable(tester, 'S01 · đang có khách');
      String text(String key) =>
          tester.widget<Text>(find.byKey(Key(key))).data!;
      expect(text('session-subtotal'), '90.000đ');
      expect(text('session-discount'), '-20.000đ');
      expect(text('session-total'), '70.000đ');
    });

    testWidgets('a table without a session has no totals', (tester) async {
      await pumpCashier(tester);
      await openSales(tester);
      await pickTable(tester, 'S03');
      expect(find.byKey(const Key('session-totals')), findsNothing);
    });

    testWidgets(
      'the pencil of a cart line changes its note and keeps one line',
      (tester) async {
        await pumpCashier(tester);
        await openSales(tester);
        await pickTable(tester, 'S03');
        await tester.tap(find.byKey(const Key('pos-product-prod-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Thêm vào giỏ'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('Sửa tùy chọn món'));
        await tester.pump();
        await tester.tap(find.byTooltip('Sửa tùy chọn món'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'ít đá');
        await tester.tap(find.text('Lưu thay đổi'));
        await tester.pumpAndSettle();
        expect(find.text('ít đá'), findsOneWidget);
        expect(find.byTooltip('Sửa tùy chọn món'), findsOneWidget);
      },
    );
  });

  group('the menu', () {
    testWidgets(
      'products are tiles with a picture area, the price and an add button',
      (tester) async {
        await pumpCashier(tester);
        await openSales(tester);
        await pickTable(tester, 'S03');
        final tile = find.byKey(const Key('pos-product-prod-1'));
        expect(tile, findsOneWidget);
        expect(
          find.descendant(of: tile, matching: find.byIcon(Icons.add)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tile, matching: find.text('Phin Sữa Đá')),
          findsOneWidget,
        );
      },
    );
  });

  group('sizes', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('the sales page fits at ${entry.key} with text x$scale', (
          tester,
        ) async {
          final api = CashierApi()
            ..addDineIn(status: 'Confirmed')
            ..addDineIn(id: 'di-2', code: 'DI-002', status: 'Preparing');
          await pumpCashier(
            tester,
            api: api,
            size: entry.value,
            textScale: scale,
          );
          await tester.ensureVisible(
            find.byKey(const Key('cashier-tab-tables')),
          );
          await tester.pump();
          await tester.tap(find.byKey(const Key('cashier-tab-tables')));
          await settle(tester);
          await tapTable(tester, const Key('cashier-table-S01'));
          await settle(tester);
          await tester.pumpAndSettle();
          await tester.ensureVisible(
            find.byKey(const Key('cashier-start-order')),
          );
          await tester.pump();
          await tester.tap(find.byKey(const Key('cashier-start-order')));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (find.byKey(const Key('order-tab-cart')).evaluate().isNotEmpty) {
            await tester.tap(find.byKey(const Key('order-tab-cart')));
            await tester.pump();
          }
          expect(tester.takeException(), isNull);
          final send = find.byKey(const Key('order-send'));
          expect(send, findsOneWidget);
          expect(
            tester.getRect(send).bottom <= entry.value.height + 0.5,
            isTrue,
            reason: 'the send button is below the window',
          );
        });
      }
    }
  });
}
