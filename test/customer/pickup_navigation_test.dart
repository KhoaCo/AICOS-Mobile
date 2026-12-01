import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/demo_pickup_repository.dart';
import 'package:aicos_mobile/screens/customer/customer_shell.dart';
import 'package:aicos_mobile/screens/customer/pickup/pickup_navigation.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

// Back from a placed pre-order must return to the screen the flow was opened from. In the combined app the customer area is
// pushed on top of the staff sign-in, so it is not the first route: closing "until the first route" used to land on the sign-in.

final _now = DateTime(2026, 11, 25, 10, 0);

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Back from a placed pre-order returns to the customer Home, not to the screen under it',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final scenario = DemoCustomerScenario();
      late CustomerHub hub;
      final repo = DemoPickupRepository(
        clock: () => _now,
        scenario: scenario,
        signedIn: () => hub.context.identity != null,
      );
      var n = 0;
      hub = CustomerHub(
        repository: DemoCustomerRepository(
          clock: () => _now,
          scenario: scenario,
        ),
        newKey: () => 'op-${++n}',
        pickupRepository: repo,
        clock: () => _now,
      );
      addTearDown(hub.dispose);
      await hub.start();
      await hub.context.login(
        CustomerDemoFixtures.customer.email,
        CustomerDemoFixtures.customerPassword,
      );

      // The app's first route is a sign-in screen; the customer area is pushed on top of it.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  key: const ValueKey('open-customer'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CustomerShell(hub: hub),
                    ),
                  ),
                  child: const Text('Tiếp tục với tư cách khách'),
                ),
              ),
            ),
          ),
        ),
      );
      await _tap(tester, 'open-customer');
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('home-pickup')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, 'home-pickup');
      await tester.tap(
        find.byKey(ValueKey('pickup-branch-${hub.pickup!.branches.first.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('product-p1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      await _tap(tester, 'pickup-to-checkout');
      await _tap(tester, 'pickup-earliest');
      await _tap(tester, 'pickup-confirm');
      expect(find.byKey(const ValueKey('pickup-code')), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('open-customer')),
        findsNothing,
        reason:
            'Back must not fall through to the screen under the customer area',
      );
      expect(find.byType(CustomerShell), findsOneWidget);
    },
  );

  testWidgets(
    'closePickupFlow removes only the flow screens and leaves the rest',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const Text('below')),
                );
              },
              child: const Text('root'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('root'));
      await tester.pumpAndSettle();
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(pickupFlowRoute<void>((_) => const Text('flow-1')));
      await tester.pumpAndSettle();
      navigator.push(pickupFlowRoute<void>((_) => const Text('flow-2')));
      await tester.pumpAndSettle();
      expect(find.text('flow-2'), findsOneWidget);

      closePickupFlow(navigator);
      await tester.pumpAndSettle();

      expect(find.text('flow-1'), findsNothing);
      expect(find.text('flow-2'), findsNothing);
      expect(find.text('below'), findsOneWidget);
    },
  );
}
