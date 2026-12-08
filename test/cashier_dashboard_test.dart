import 'dart:convert';
import 'package:aicos_mobile/controllers/cashier_dashboard_controller.dart';
import 'package:aicos_mobile/controllers/main_staff_controller.dart';
import 'package:aicos_mobile/models/cashier_dashboard_data.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_cashier_dashboard_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/cashier_overview_screen.dart';
import 'package:aicos_mobile/screens/main_staff_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/app_bottom_navigation.dart';
import 'package:aicos_mobile/widgets/cashier/cashier_home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'main_identity_repository_test.dart' show authResponse;

http.Response answer(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

JsonObject shiftData({bool closed = false}) => {
  'id': 'shift',
  'branchId': 'branch-id',
  'cashierId': 'user-id',
  'code': 'CA-TEST',
  'status': closed ? 'CLOSED' : 'OPEN',
  'openedAtUtc': DateTime.now()
      .toUtc()
      .subtract(const Duration(hours: 1))
      .toIso8601String(),
  'closedAtUtc': closed ? DateTime.now().toUtc().toIso8601String() : null,
  'openingCash': 100000,
  'cashCollected': 50000,
  'expectedCash': 150000,
  'paidBills': 2,
  'version': 1,
  'canClose': !closed,
};

JsonObject collectionData(Uri uri) {
  final from = DateTime.parse(uri.queryParameters['from']!);
  return {
    'branchId': 'branch-id',
    'from': uri.queryParameters['from'],
    'to': uri.queryParameters['to'],
    'confirmedCollected': 75000,
    'cashCollected': 25000,
    'qrCollected': 50000,
    'otherCollected': 0,
    'transactions': 2,
    'metric': 'CONFIRMED_COLLECTIONS_NOT_NET_SALES',
    'hasMore': false,
    'rows': [
      for (var i = 0; i < 2; i++)
        {
          'eventId': 'receipt-$i',
          'branchId': 'branch-id',
          'method': i == 0 ? 'Cash' : 'QR',
          'amount': i == 0 ? 25000 : 50000,
          'paidAtUtc': from.add(Duration(hours: i + 1)).toIso8601String(),
          'reference': 'REF-$i',
          'billId': 'bill-$i',
        },
    ],
  };
}

JsonObject billData(String session) => {
  'id': 'bill-$session',
  'branchId': 'branch-id',
  'sessionId': session,
  'status': 'DRAFT',
  'fingerprint': 'f' * 64,
  'needsReconciliation': false,
  'orderingAcknowledged': false,
  'payment': null,
  'quote': {
    'branchId': 'branch-id',
    'sessionId': session,
    'tableId': 'table-$session',
    'tableCode': session,
    'fingerprint': 'f' * 64,
    'total': 100000,
    'subtotal': 100000,
    'discount': 0,
    'tax': 0,
    'serviceFee': 0,
    'lines': [
      {
        'orderCode': 'ORDER',
        'name': 'Cà phê',
        'options': 'Ít đá',
        'quantity': 2,
        'unitPrice': 50000,
        'total': 100000,
      },
    ],
  },
};

Future<({CashierDashboardController controller, List<http.Request> reads})>
dashboard({
  List<JsonObject>? shifts,
  int sessions = 0,
  bool unavailable = false,
  bool multiRole = false,
  Object Function(JsonObject)? changeCollection,
  Map<String, String> billErrors = const {},
  String branch = 'branch-id',
}) async {
  final reads = <http.Request>[];
  final identity = MainIdentityRepository(
    MainBackendClient(
      baseUrl: Uri.parse('https://gateway.test'),
      client: MockClient((r) async {
        if (r.url.path.endsWith('/login')) {
          if (!multiRole) return authResponse();
          final json = jsonDecode(authResponse().body) as JsonObject;
          (json['user'] as JsonObject)['role'] = 'Server';
          (json['user'] as JsonObject)['roles'] = ['Server', 'Cashier'];
          return answer(json);
        }
        reads.add(r);
        if (r.url.path.endsWith('/me')) {
          return answer(
            (jsonDecode(authResponse().body) as JsonObject)['user']
                as JsonObject,
          );
        }
        if (r.url.path.endsWith('/branches/branch-id')) {
          return answer({'id': 'branch-id', 'name': 'Trung tâm'});
        }
        if (r.url.path.endsWith('/floor-plan')) return answer({}, 503);
        if (r.url.path.endsWith('/cashier-shifts')) {
          return unavailable
              ? answer({}, 503)
              : answer(shifts ?? [shiftData()]);
        }
        if (r.url.path.endsWith('/collections')) {
          return unavailable
              ? answer({}, 503)
              : answer(
                  changeCollection?.call(collectionData(r.url)) ??
                      collectionData(r.url),
                );
        }
        if (r.url.path.endsWith('/capabilities')) {
          return answer({'durableTableTransfer': false});
        }
        if (r.url.path.endsWith('/sessions')) {
          return answer([
            for (var i = 0; i < sessions; i++)
              {
                'id': 'S$i',
                'tableId': 'table-S$i',
                'tableCode': 'S$i',
                'openedAtUtc': '2026-11-15T01:00:00Z',
                'due': 100000,
              },
          ]);
        }
        if (r.url.path.endsWith('/bills')) {
          final code = billErrors[r.url.queryParameters['sessionId']];
          if (code != null) return answer({'errorCode': code}, 409);
          return unavailable
              ? answer({}, 503)
              : answer(billData(r.url.queryParameters['sessionId']!));
        }
        return answer([], 404);
      }),
    ),
  );
  await identity.login('cashier', 'test-only');
  return (
    controller: CashierDashboardController(
      MainCashierDashboardRepository(
        MainOperationsRepository(identity),
        branch,
      ),
    ),
    reads: reads,
  );
}

void main() {
  test('Vietnam period has explicit exclusive UTC boundaries', () {
    final day = CashierPeriod(DateTime(2026, 11, 15), DateTime(2026, 11, 15));
    expect(day.from, DateTime.utc(2026, 11, 14, 17));
    expect(day.to, DateTime.utc(2026, 11, 15, 17));
    expect(day.contains(day.from), isTrue);
    expect(day.contains(day.to), isFalse);
  });
  test(
    'GET composition keeps shift cash separate from branch day QR and bills bounded',
    () async {
      final h = await dashboard(sessions: 8);
      final c = h.controller;
      addTearDown(c.dispose);
      await c.load();
      expect(c.currentShift!['cashCollected'], 50000);
      expect(c.collections!.cash, 25000);
      expect(c.collections!.qr, 50000);
      expect(c.currentShift!['expectedCash'], 150000);
      expect(c.bills.length, 6);
      expect(c.hasMore, isTrue);
      expect(h.reads.where((r) => r.url.path.endsWith('/bills')).length, 6);
      expect(h.reads.every((r) => r.method == 'GET'), isTrue);
      expect(h.reads.any((r) => r.url.path.contains('/transfers')), isFalse);
      await c.more();
      expect(c.bills.length, 8);
      expect(c.hasMore, isFalse);
      await c.load();
      expect(h.reads.every((r) => r.method == 'GET'), isTrue);
    },
  );
  test(
    'an account refused by the app says why, not "check the connection"',
    () async {
      // The signed-in cashier belongs to branch-id; this dashboard was opened for another branch.
      final h = await dashboard(branch: 'other-branch');
      final c = h.controller;
      addTearDown(c.dispose);
      await c.load();
      const reason = 'Tài khoản không được xem thu ngân tại chi nhánh này.';
      expect(c.shiftError, reason);
      expect(c.collectionsError, reason);
      expect(c.billsError, reason);
      expect(c.capabilitiesError, reason);
      expect(c.shifts, isEmpty);
      expect(c.collections, isNull);
      // Nothing was asked of the Backend for a branch the account may not read.
      expect(
        h.reads.any((r) => r.url.path.contains('/cashier-shifts')),
        isFalse,
      );
      expect(h.reads.any((r) => r.url.path.endsWith('/collections')), isFalse);
    },
  );
  test(
    'wrong branch, period, pending receipt and inconsistent totals are never displayed',
    () async {
      for (final mutate in <Object Function(JsonObject)>[
        (j) => {...j, 'branchId': 'other'},
        (j) => {...j, 'confirmedCollected': 999},
        (j) => {...j, 'from': '2020-01-01T00:00:00Z'},
        (j) {
          (j['rows'] as List)[0]['status'] = 'PENDING';
          return j;
        },
        (j) => {...j, 'cashCollected': 50000, 'qrCollected': 25000},
      ]) {
        final h = await dashboard(changeCollection: mutate);
        await h.controller.load();
        expect(h.controller.collections, isNull);
        expect(h.controller.collectionsError, isNotNull);
        h.controller.dispose();
      }
    },
  );
  test(
    'SERVER plus CASHIER uses existing authorization without switching role',
    () async {
      final h = await dashboard(multiRole: true);
      addTearDown(h.controller.dispose);
      await h.controller.load();
      expect(h.controller.collections, isNotNull);
      expect(h.controller.shiftError, isNull);
      expect(
        h.controller.repository.operations.identity.user!.hasRole('Server'),
        isTrue,
      );
    },
  );
  test('feature OFF reports unavailable and causes no writes', () async {
    final h = await dashboard(unavailable: true, sessions: 1);
    addTearDown(h.controller.dispose);
    await h.controller.load();
    expect(h.controller.shiftError, isNotNull);
    expect(h.controller.collections, isNull);
    expect(h.controller.billsError, isNotNull);
    expect(h.reads.every((r) => r.method == 'GET'), isTrue);
  });

  test(
    'empty and legacy sessions do not hide other payable session bills',
    () async {
      final h = await dashboard(
        sessions: 3,
        billErrors: {'S0': 'billing.empty', 'S1': 'billing.legacy_payment'},
      );
      addTearDown(h.controller.dispose);
      await h.controller.load();
      expect(h.controller.bills, hasLength(1));
      expect(h.controller.bills.single.bill.sessionId, 'S2');
      expect(h.controller.checkedSessions, 3);
      expect(h.controller.billsError, contains('Bàn S1'));
      expect(h.controller.billsError, contains('đối soát'));
      expect(h.controller.billsError, isNot(contains('chưa cung cấp')));
      expect(h.reads.every((r) => r.method == 'GET'), isTrue);
    },
  );

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'Cashier Home and overview render at $width with scoped amounts and disabled group payment',
      (tester) async {
        tester.view.physicalSize = Size(width, 950);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final h = await dashboard(sessions: 1);
        final c = h.controller;
        await c.load();
        var shiftPressed = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: CashierHomeDashboard(
                controller: c,
                user: c.repository.operations.identity.user!,
                branch: 'Trung tâm',
                onShift: () => shiftPressed++,
                onTables: () {},
                onTakeaway: () {},
                onOverview: () {},
                onBills: () {},
                onBill: (_) {},
                onNotifications: () {},
                onProfile: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Đang mở'), findsOneWidget);
        expect(find.text('150.000đ'), findsOneWidget);
        await tester.tap(find.text('Xem chi tiết ca'));
        expect(shiftPressed, 1);
        await tester.scrollUntilVisible(find.text('Tách Bill'), 250);
        await tester.pumpAndSettle();
        final split = tester.widget<OutlinedButton>(
          find.ancestor(
            of: find.text('Tách Bill'),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(split.onPressed, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: CashierOverviewScreen(controller: c, branch: 'Trung tâm'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Cơ cấu khoản thu chi nhánh'),
          200,
        );
        await tester.pumpAndSettle();
        expect(
          find.text('33.3%'),
          findsNothing,
        ); // Percentages include their method labels; no fabricated growth rate.
        expect(find.textContaining('66.7%'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        c.dispose();
      },
    );
  }
  for (final closed in [false, true]) {
    testWidgets(
      'shift state ${closed ? 'CLOSED' : 'no open shift'} is explicit',
      (tester) async {
        final h = await dashboard(
          shifts: closed ? [shiftData(closed: true)] : [],
        );
        await h.controller.load();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: CashierHomeDashboard(
                controller: h.controller,
                user: h.controller.repository.operations.identity.user!,
                branch: 'Chi nhánh',
                onShift: () {},
                onTables: () {},
                onTakeaway: () {},
                onOverview: () {},
                onBills: () {},
                onBill: (_) {},
                onNotifications: () {},
                onProfile: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(closed ? 'Đã kết ca' : 'Chưa mở ca'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        h.controller.dispose();
      },
    );
  }
  testWidgets('loading does not claim there is no open cashier shift', (
    tester,
  ) async {
    final h = await dashboard();
    h.controller.busy = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CashierHomeDashboard(
            controller: h.controller,
            user: h.controller.repository.operations.identity.user!,
            branch: 'Trung tâm',
            onShift: () {},
            onTables: () {},
            onTakeaway: () {},
            onOverview: () {},
            onBills: () {},
            onBill: (_) {},
            onNotifications: () {},
            onProfile: () {},
          ),
        ),
      ),
    );
    expect(find.text('Đang tải dữ liệu thu ngân…'), findsOneWidget);
    expect(find.text('Chưa mở ca'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    h.controller.dispose();
  });
  testWidgets('cashier bottom navigation preserves noncashier destinations', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNavigation(
            selectedIndex: 0,
            onSelected: (_) {},
            cashierMode: true,
          ),
        ),
      ),
    );
    expect(find.text('Hóa đơn'), findsOneWidget);
    expect(find.text('Ca thu ngân'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNavigation(
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Đơn hàng'), findsOneWidget);
    expect(find.text('Thông báo'), findsOneWidget);
  });
  testWidgets(
    'cashier navigation stays usable when Table API is unavailable, without mutations',
    (tester) async {
      final h = await dashboard();
      final state = MainStaffController(h.controller.repository.operations);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainStaffScreen(controller: state),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('AICOS'), findsOneWidget);
      expect(find.text('75.000đ'), findsOneWidget);
      expect(find.text('Đang mở'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(NavigationDestination, 'Ca thu ngân'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Kết ca / Đối soát'), findsOneWidget);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text('75.000đ'), findsOneWidget);
      expect(h.reads.every((r) => r.method == 'GET'), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      state.dispose();
      h.controller.dispose();
    },
  );
}
