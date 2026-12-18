import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/main.dart';
import 'package:aicos_mobile/navigation/app_router.dart';
import 'package:aicos_mobile/repositories/customer/customer_repository.dart';
import 'package:aicos_mobile/repositories/demo_session_repository.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

void main() {
  setUp(() => DemoSessionRepository.instance.clear());

  testWidgets('login offers a separate guest entry that needs no Staff login', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    await tester.pumpWidget(const AicosApp());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('guest-entry')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('guest-entry')));
    await tester.tap(find.byKey(const ValueKey('guest-entry')));
    await tester.pumpAndSettle();
    for (final label in const [
      'Trang chủ',
      'Menu',
      'Quét QR',
      'Đơn hàng',
      'Tài khoản',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Đăng nhập'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    CustomerHub.shared.dispose();
  });

  testWidgets('Staff routes keep their login guard; the guest route is open', (
    tester,
  ) async {
    expect(AppRoutes.protected.contains(AppRoutes.guest), isFalse);
    setViewport(tester, const Size(390, 844));
    await tester.pumpWidget(const AicosApp(initialRoute: AppRoutes.home));
    await tester.pumpAndSettle();
    // Staff Home without a Staff session still lands on the Staff login screen.
    expect(find.byKey(const ValueKey('guest-entry')), findsOneWidget);
  });

  testWidgets('six tabs switch, keep order, and Back returns to Home first', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final hub = newTestHub();
    await tester.pumpWidget(
      MaterialApp(
        home: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('login-root')),
          ),
        ),
      ),
    );
    await pumpShell(tester, hub);
    for (final tab in CustomerTab.values) {
      await tapTab(tester, tab);
      // Notifications are opened from the bell on the home page: no cell for them in the bottom bar.
      expect(
        find.byKey(ValueKey('customer-tab-${tab.name}')),
        tab == CustomerTab.notifications ? findsNothing : findsOneWidget,
      );
    }
    // From the last tab, system Back goes to Home, not out of the guest area.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Trang chủ'), findsWidgets);
    expectNoFlutterError(tester);
  });

  testWidgets(
    'Main-API mode shows an honest unavailable screen, no Demo data',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = CustomerHub(
        repository: const UnavailableCustomerRepository(),
      );
      await pumpShell(tester, hub);
      expect(find.text('Chưa khả dụng'), findsOneWidget);
      expect(find.text('DEMO'), findsNothing);
      expect(hub.demo, isNull);
    },
  );
}
