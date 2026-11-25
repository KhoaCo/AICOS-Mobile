import 'package:aicos_mobile/config/main_backend_config.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/repositories/customer/customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/screens/customer/customer_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

/// Compile-time isolation: run once with AICOS_MAIN_API=false (Demo) and once with =true (Main API).
/// Main mode must never create the Demo repository, the Demo driver or a fake confirmation.
void main() {
  test('app hub follows the compile-time mode', () {
    final hub = CustomerHub.forApp();
    if (MainBackendConfig.enabled) {
      // Real Backend R1: public browse only. Never the Demo repository, never fixture data.
      expect(hub.repository, isA<MainCustomerRepository>());
      expect(hub.repository.capabilities.browse, isTrue);
      expect(hub.repository.capabilities.cart, isFalse);
      expect(hub.demo, isNull);
      expect(hub.isDemo, isFalse);
    } else {
      expect(hub.repository, isA<DemoCustomerRepository>());
      expect(hub.demo, isNotNull);
    }
    hub.dispose();
  });

  testWidgets(
    'Main mode opens browse-only with no Demo UI; Demo mode shows the shell',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = CustomerHub.forApp();
      await tester.pumpWidget(MaterialApp(home: CustomerShell(hub: hub)));
      await tester.pumpAndSettle();
      if (MainBackendConfig.enabled) {
        // No Backend is reachable in tests (HTTP 400): the guest area still opens, shows its own error, and no Demo UI.
        expect(find.text('DEMO'), findsNothing);
        expect(find.byKey(const ValueKey('open-demo-panel')), findsNothing);
        expect(find.text('Chưa tải được dữ liệu'), findsOneWidget);
        expect(find.byKey(const ValueKey('customer-tab-scan')), findsOneWidget);
      } else {
        expect(find.byKey(const ValueKey('customer-tab-scan')), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      hub.dispose();
    },
  );

  test('the unavailable repository fails every call honestly', () async {
    const repo = UnavailableCustomerRepository();
    await expectLater(repo.branches(), throwsA(isA<Object>()));
    await expectLater(repo.resolveQr('x'), throwsA(isA<Object>()));
    await expectLater(repo.login('a@b.c', 'x'), throwsA(isA<Object>()));
    expect(repo.isDemo, isFalse);
  });
}
