import 'package:aicos_mobile/widgets/desktop/aicos_logo_on_dark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show setWindow, windowSizes;

List<Map<String, dynamic>> notices() => [
  {
    'id': 'n1',
    'kind': 'TableBillRequested',
    'title': 'Bàn S01 xin tính tiền',
    'body': 'Khách bàn S01 đã bấm xin tính tiền.',
    'isRead': false,
    'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
  },
  {
    'id': 'n2',
    'kind': 'OrderReady',
    'title': 'Đơn TA-001 sẵn sàng',
    'body': 'Đơn mang về đã sẵn sàng.',
    'isRead': false,
    'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
  },
  {
    'id': 'n3',
    'kind': 'OrderReady',
    'title': 'Đã đọc',
    'body': 'Một thông báo đã đọc.',
    'isRead': true,
    'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
  },
];

void main() {
  group('sidebar and header', () {
    testWidgets(
      'a wide window lists the Cashier sections in the sidebar and greets the signed-in person',
      (tester) async {
        await pumpCashier(tester);
        for (final key in [
          'home',
          'tables',
          'order',
          'takeaway',
          'orders',
          'shifts',
          'notifications',
        ]) {
          expect(find.byKey(Key('cashier-tab-$key')), findsOneWidget);
        }
        // Items, not chips: the sections are items of the sidebar (the chips left are the filters of the home table).
        expect(
          find.byWidgetPredicate(
            (w) =>
                w is ChoiceChip &&
                (w.key?.toString().contains('cashier-tab') ?? false),
          ),
          findsNothing,
        );
        expect(find.byKey(const Key('cashier-greeting')), findsOneWidget);
        expect(find.textContaining('Xin chào, '), findsOneWidget);
        // The brand artwork is the sidebar's logo (not a stand-in icon).
        expect(find.byType(AicosLogoOnDark), findsOneWidget);
        expect(find.text('Bán hàng'), findsWidgets);
        expect(find.text('Đơn hàng'), findsWidgets);
      },
    );

    testWidgets('the header says whether a shift is open', (tester) async {
      await pumpCashier(tester);
      expect(find.text('Đang mở ca'), findsOneWidget);
    });

    testWidgets('without an open shift the header says so', (tester) async {
      await pumpCashier(tester, api: CashierApi()..hasOpenShift = false);
      expect(find.text('Chưa mở ca'), findsOneWidget);
    });

    testWidgets(
      'the bell shows the count of unread notifications and opens them',
      (tester) async {
        final api = CashierApi()..notificationItems.addAll(notices());
        await pumpCashier(tester, api: api);
        expect(
          find.descendant(
            of: find.byKey(const Key('cashier-bell')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('cashier-bell')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.text('Bàn S01 xin tính tiền'), findsOneWidget);
      },
    );

    testWidgets('no unread notification, no badge', (tester) async {
      await pumpCashier(tester);
      expect(
        find.descendant(
          of: find.byKey(const Key('cashier-bell')),
          matching: find.byType(Badge),
        ),
        findsOneWidget,
      );
      final badge = tester.widget<Badge>(
        find.descendant(
          of: find.byKey(const Key('cashier-bell')),
          matching: find.byType(Badge),
        ),
      );
      expect(badge.isLabelVisible, isFalse);
    });

    testWidgets('choosing an item of the sidebar switches the section', (
      tester,
    ) async {
      await pumpCashier(tester);
      await tester.tap(find.byKey(const Key('cashier-tab-shifts')));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shifts-empty')), findsNothing);
      expect(find.byKey(const Key('shifts-tab-current')), findsOneWidget);
    });

    testWidgets(
      'a narrow window keeps the sections as chips above the content',
      (tester) async {
        await pumpCashier(tester, size: const Size(700, 600));
        expect(find.byType(ChoiceChip), findsWidgets);
        expect(find.byKey(const Key('cashier-greeting')), findsNothing);
        await tester.ensureVisible(find.byKey(const Key('cashier-tab-shifts')));
        await tester.tap(find.byKey(const Key('cashier-tab-shifts')));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('shifts-tab-current')), findsOneWidget);
      },
    );

    testWidgets('resizing keeps the section across sidebar and chips', (
      tester,
    ) async {
      await pumpCashier(tester);
      await tester.tap(find.byKey(const Key('cashier-tab-shifts')));
      await settle(tester);
      await tester.pumpAndSettle();
      setWindow(tester, const Size(700, 600));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shifts-tab-current')), findsOneWidget);
      setWindow(tester, const Size(1366, 768));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shifts-tab-current')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('page-title'))).data,
        'Ca thu ngân',
        reason: 'the page has its own header, so the greeting gives way',
      );
      expect(find.byKey(const Key('cashier-greeting')), findsNothing);
    });

    testWidgets(
      'every page without a mockup still has a title and the controls',
      (tester) async {
        await pumpCashier(tester);
        for (final (tab, title) in [
          ('shifts', 'Ca thu ngân'),
          ('transactions', 'Lịch sử giao dịch'),
          ('notifications', 'Thông báo'),
          ('settings', 'Cài đặt'),
        ]) {
          await tester.ensureVisible(find.byKey(Key('cashier-tab-$tab')));
          await tester.tap(find.byKey(Key('cashier-tab-$tab')));
          await settle(tester);
          await tester.pumpAndSettle();
          expect(
            tester.widget<Text>(find.byKey(const Key('page-title'))).data,
            title,
          );
          expect(
            find.byKey(const Key('cashier-bell')),
            findsOneWidget,
            reason: tab,
          );
          expect(
            find.byKey(const Key('cashier-refresh')),
            findsOneWidget,
            reason: tab,
          );
        }
      },
    );

    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('the frame fits at ${entry.key} with text x$scale', (
          tester,
        ) async {
          final api = CashierApi()..notificationItems.addAll(notices());
          await pumpCashier(
            tester,
            api: api,
            size: entry.value,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          // Sign-out is in the sidebar when there is room, and in the drawer in a narrow window.
          expect(
            find.byKey(const Key('desktop-logout')),
            entry.value.width >= 960 ? findsOneWidget : findsNothing,
          );
        });
      }
    }
  });
}
