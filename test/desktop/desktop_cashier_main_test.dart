import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import '../main_identity_repository_test.dart' show repository;
import 'cashier_api_fake.dart';
import 'desktop_test_helpers.dart' show setWindow;

void main() {
  testWidgets('home shows the hệ thống numbers and sends nothing but reads', (
    tester,
  ) async {
    final (api, _) = await pumpCashier(tester);
    expect(find.text('75.000đ'), findsOneWidget);
    expect(find.textContaining('CA-TEST'), findsWidgets);
    expect(find.text('ĐANG MỞ'), findsOneWidget);
    // The pending bill of S01 is listed (S02 has no bill yet).
    expect(find.textContaining('Bàn S01'), findsWidgets);
    expect(api.writes, isEmpty);
    expect(find.textContaining('chưa nối API thật'), findsNothing);
  });

  testWidgets(
    'a cashier without an open shift is told so, with no invented numbers',
    (tester) async {
      await pumpCashier(tester, api: CashierApi()..hasOpenShift = false);
      expect(find.text('CHƯA MỞ CA'), findsOneWidget);
      expect(find.textContaining('chưa mở ca'), findsOneWidget);
    },
  );

  testWidgets('a table with a session shows its bill: lines, totals and status', (
    tester,
  ) async {
    final (api, _) = await pumpCashier(tester);
    await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cashier-tab-tables')));
    await settle(tester);
    expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);
    expect(
      find.byKey(const Key('table-bill-badge-S01')),
      findsOneWidget,
      reason: 'the table that asked for the bill carries the badge',
    );

    await tapTable(tester, const Key('cashier-table-S01'));
    await settle(tester);
    expect(find.text('Bàn S01'), findsOneWidget);
    expect(find.textContaining('Phin Sữa Đá'), findsOneWidget);
    expect(find.text('Size M · 50% đường'), findsOneWidget);
    expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);
    expect(find.text('Chưa thanh toán'), findsWidgets);
    // The note sits below the orders of the session, so a short list needs a scroll before it is built.
    final note = find.textContaining('chưa có trên Windows');
    for (var i = 0; i < 30 && note.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -80));
      await tester.pump();
    }
    expect(note, findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets(
    'empty, sessionless and out-of-service tables explain themselves',
    (tester) async {
      await pumpCashier(tester);
      await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('cashier-tab-tables')));
      await settle(tester);

      await tapTable(tester, const Key('cashier-table-S02'));
      await settle(tester);
      expect(
        find.textContaining('chưa có món nào để tính bill'),
        findsOneWidget,
      );

      await tapTable(tester, const Key('cashier-table-S03'));
      await settle(tester);
      expect(find.textContaining('chưa có phiên gọi món'), findsOneWidget);

      await tapTable(tester, const Key('cashier-table-S04'));
      await settle(tester);
      expect(find.textContaining('ngừng phục vụ'), findsWidgets);
    },
  );

  testWidgets('tapping a pending bill opens that table in the Tables section', (
    tester,
  ) async {
    await pumpCashier(tester);
    final tile = find.textContaining('Bàn S01').first;
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await settle(tester);
    expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);
    expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);
  });

  testWidgets('a failed floor plan shows the error with retry and recovers', (
    tester,
  ) async {
    final api = CashierApi()..floorPlanFails = true;
    await pumpCashier(tester, api: api);
    await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cashier-tab-tables')));
    await settle(tester);
    expect(find.text('Chưa tải được sơ đồ bàn'), findsOneWidget);
    expect(find.textContaining('chưa cung cấp hoặc chưa bật'), findsOneWidget);
    api.floorPlanFails = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);
  });

  testWidgets('a sign-in ended by the hệ thống returns to the sign-in screen', (
    tester,
  ) async {
    final api = CashierApi();
    final (_, session) = await pumpCashier(tester, api: api);
    api.unauthorizedSessions = true;
    await tester.tap(find.byKey(const Key('cashier-refresh')));
    await settle(tester);
    expect(session.signedIn, isFalse);
    expect(find.byKey(const Key('login-submit')), findsOneWidget);
  });

  testWidgets('the selected table survives wide, medium and narrow windows', (
    tester,
  ) async {
    await pumpCashier(tester);
    await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cashier-tab-tables')));
    await settle(tester);
    await tapTable(tester, const Key('cashier-table-S01'));
    await settle(tester);

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    expect(find.text('Bàn S01'), findsOneWidget);
    expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);

    tester.view.physicalSize = const Size(640, 480);
    await tester.pump();
    // Narrow: the detail alone, with a way back to the map.
    expect(find.byKey(const Key('cashier-detail-back')), findsOneWidget);
    // The detail list is built lazily and the pinned buttons take room at this height: scroll until the bill total is built.
    for (
      var i = 0;
      i < 20 && find.text('Tổng Bill phiên bàn').evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -60));
      await tester.pump();
    }
    expect(find.text('Tổng Bill phiên bàn'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
    await tester.pump();
    await tester.tap(find.byKey(const Key('cashier-detail-back')));
    await tester.pump();
    expect(find.byKey(const Key('cashier-table-S01')), findsOneWidget);

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final entry in {
    '640x480': const Size(640, 480),
    '1024x768': const Size(1024, 768),
    '1366x768': const Size(1366, 768),
  }.entries) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('home and tables fit at ${entry.key} @${scale}x', (
        tester,
      ) async {
        setWindow(tester, entry.value, textScale: scale);
        final session = DesktopSession(
          MainDesktopAuth(
            repository(MockClient(CashierApi().handle)),
            tenantCode: 't',
          ),
        );
        addTearDown(session.dispose);
        await session.loadBranches();
        await session.signIn(
          account: 'a',
          password: 'b',
          branchId: 'branch-id',
        );
        await tester.pumpWidget(DesktopApp(session: session));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('cashier-tab-tables')));
        await settle(tester);
        await tapTable(tester, const Key('cashier-table-S01'));
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a manager gets the real Cashier workspace, not a Demo one', (
    tester,
  ) async {
    final api = CashierApi()..role = 'BranchManager';
    await pumpCashier(tester, api: api);
    expect(find.byKey(const Key('cashier-tab-home')), findsOneWidget);
    expect(find.byKey(const Key('pos-send-order')), findsNothing);
    expect(find.text('MÁY CHỦ'), findsOneWidget);
  });
}
