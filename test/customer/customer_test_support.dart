import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/screens/customer/customer_shell.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/customer/customer_bottom_navigation.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshot_support.dart';

/// Viewports of the responsive matrix (width x height) plus the text scales that must hold without overflow.
const customerViewports = <(String, Size)>[
  ('320x568', Size(320, 568)),
  ('360x640', Size(360, 640)),
  ('390x844', Size(390, 844)),
  ('430x932', Size(430, 932)),
  ('600x960', Size(600, 960)),
  ('800x1280', Size(800, 1280)),
  ('1280x800', Size(1280, 800)),
  ('844x390', Size(844, 390)),
];

const customerTextScales = [1.0, 1.3, 2.0];

DemoCustomerRepository newDemoRepository({
  DemoCustomerScenario? scenario,
  DateTime? now,
}) => DemoCustomerRepository(
  clock: () => now ?? DateTime(2026, 11, 25, 10, 0),
  scenario: scenario ?? DemoCustomerScenario(),
);

/// Deterministic keys: op-1, op-2 … so retries can be asserted.
CustomerHub newTestHub({DemoCustomerRepository? repository}) {
  var seq = 0;
  return CustomerHub(
    repository: repository ?? newDemoRepository(),
    newKey: () => 'op-${++seq}',
  );
}

void setViewport(
  WidgetTester tester,
  Size size, {
  double scale = 1,
  double ratio = 1,
}) {
  tester.view.physicalSize = size * ratio;
  tester.view.devicePixelRatio = ratio;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> pumpShell(
  WidgetTester tester,
  CustomerHub hub, {
  CustomerTab tab = CustomerTab.home,
}) async {
  await tester.pumpWidget(
    captureBoundary(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: CustomerShell(hub: hub, initialTab: tab),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapTab(WidgetTester tester, CustomerTab tab) async {
  final cell = find.byKey(ValueKey('customer-tab-${tab.name}'));
  if (cell.evaluate().isNotEmpty) {
    await tester.tap(cell);
  } else {
    // Notifications are not a cell of the bottom bar: the bell on the home page opens them.
    CustomerScope.of(
      tester.element(find.byType(CustomerBottomNavigation)),
    ).goToTab(tab);
  }
  await tester.pumpAndSettle();
}

/// Asserts no Flutter exception (overflow included) was raised.
void expectNoFlutterError(WidgetTester tester) {
  final error = tester.takeException();
  expect(error, isNull, reason: '$error');
}

/// A default-configuration cart line for a catalog product.
abstract final class CartItemFixture {
  static CartItem drink(CustomerHub hub, {String id = 'p1', String note = ''}) {
    final product = hub.catalog.productById(id)!;
    return CartItem(
      id: '',
      product: product,
      size: product.sizes.first,
      quantity: 1,
      toppings: const [],
      sugar: product.supportsSugar ? '100%' : null,
      ice: product.supportsIce ? 'Bình thường' : null,
      note: note,
    );
  }
}
