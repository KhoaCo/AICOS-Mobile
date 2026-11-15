import 'dart:io';

import 'package:aicos_mobile/controllers/cashier_dashboard_controller.dart';
import 'package:aicos_mobile/controllers/main_staff_controller.dart';
import 'package:aicos_mobile/models/cashier_dashboard_data.dart';
import 'package:aicos_mobile/repositories/main_cashier_dashboard_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/cashier_overview_screen.dart';
import 'package:aicos_mobile/screens/main_cashier_shift_screen.dart';
import 'package:aicos_mobile/screens/main_staff_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/cashier/cashier_home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

// Invoked only by the guarded disposable Backend runner; no default URL/secrets.
void main() {
  final env = Platform.environment;
  testWidgets(
    'real Gateway Dashboard ${env['AICOS_DASHBOARD_STAGE'] ?? 'unconfigured'}',
    (tester) async {
      final url = Uri.parse(env['AICOS_BILL_STACK_URL']!);
      expect(url.host, '127.0.0.1');
      expect(url.port, isNot(anyOf(8080, 8081, 5101)));
      final saved = HttpOverrides.current;
      HttpOverrides.global = null;
      final transport = IOClient(HttpClient());
      HttpOverrides.global = saved;
      addTearDown(transport.close);
      final identity = MainIdentityRepository(
        MainBackendClient(baseUrl: url, client: transport),
      );
      final branch = env['AICOS_BILL_STACK_BRANCH']!;
      late CashierDashboardController dashboard;
      await tester.runAsync(() async {
        await identity.login(
          env['AICOS_BILL_STACK_LOGIN']!,
          env['AICOS_BILL_STACK_PASSWORD']!,
          branchId: branch,
        );
        expect(identity.user!.fullName, 'Test cashier');
        expect(identity.user!.branchId, branch);
        dashboard = CashierDashboardController(
          MainCashierDashboardRepository(
            MainOperationsRepository(identity),
            branch,
          ),
        );
        await dashboard.load();
      });
      addTearDown(dashboard.dispose);
      expect(dashboard.shiftError, isNull);
      expect(dashboard.billsError, isNull);
      final unavailable = env['AICOS_DASHBOARD_STAGE'] == 'REPORTING_OFFLINE';
      if (unavailable) {
        expect(dashboard.collections, isNull);
        expect(dashboard.collectionsError, isNotNull);
      } else {
        expect(dashboard.collectionsError, isNull);
        expect(
          dashboard.collections!.cash,
          int.parse(env['AICOS_EXPECT_CASH']!),
        );
        expect(dashboard.collections!.qr, int.parse(env['AICOS_EXPECT_QR']!));
      }
      final shift = env['AICOS_EXPECT_SHIFT']!;
      expect(dashboard.currentShift != null, shift == 'OPEN');
      if (shift == 'CLOSED') expect(dashboard.lastClosed, isNotNull);
      for (final width in [360.0, 393.0, 430.0]) {
        await tester.binding.setSurfaceSize(Size(width, 900));
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: CashierHomeDashboard(
                controller: dashboard,
                user: identity.user!,
                branch: 'Test Branch',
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
        await tester.pump();
        expect(find.textContaining('Test Branch'), findsWidgets);
        expect(
          find.text(switch (shift) {
            'OPEN' => 'Đang mở',
            'CLOSED' => 'Đã kết ca',
            _ => 'Chưa mở ca',
          }),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CashierOverviewScreen(
            controller: dashboard,
            branch: 'Test Branch',
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Tổng quan thu ngân'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (!unavailable) {
        final now = dashboard.period.first;
        await tester.runAsync(
          () => dashboard.load(
            range: CashierPeriod(
              now.subtract(const Duration(days: 1)),
              now.subtract(const Duration(days: 1)),
            ),
          ),
        );
        expect(dashboard.collections!.total, 0);
        await tester.runAsync(
          () => dashboard.load(range: CashierPeriod.today()),
        );
        expect(
          dashboard.collections!.cash,
          int.parse(env['AICOS_EXPECT_CASH']!),
        );
      }
      // Real router reloads actor/branch from Identity and keeps cashier tabs.
      final state = MainStaffController(dashboard.repository.operations);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MainStaffScreen(controller: state),
          ),
        );
        await tester.pump();
        for (var i = 0; i < 100; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          if (state.user != null && !state.busy) break;
        }
      });
      await tester.pump();
      expect(find.text('Ca thu ngân'), findsWidgets);
      expect(find.text('Hóa đơn'), findsWidgets);
      expect(state.branchId, branch);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        await tester.tap(find.text('Ca thu ngân').last);
        await tester.pump();
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      await tester.pump();
      expect(find.byType(MainCashierShiftScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        await tester.tap(find.text('Trang chủ').last);
        await tester.pump();
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      await tester.pump();
      expect(find.byType(CashierHomeDashboard), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => tester.pumpWidget(const SizedBox.shrink()));
      state.dispose();
      await tester.runAsync(() async {
        await identity.login(
          'cashier2@billstack.invalid',
          env['AICOS_BILL_STACK_PASSWORD']!,
          branchId: branch,
        );
        await dashboard.load();
      });
      expect(dashboard.collections, isNull);
      expect(dashboard.shifts, isEmpty);
      expect(dashboard.bills, isEmpty);
      await tester.binding.setSurfaceSize(null);
    },
    skip: env['AICOS_DASHBOARD_STAGE'] == null,
  );
}
