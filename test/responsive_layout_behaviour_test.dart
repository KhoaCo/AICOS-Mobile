import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/mock_product_repository.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/adaptive_sheet_body.dart';
import 'package:aicos_mobile/widgets/cashier/cashier_quick_actions.dart';
import 'package:aicos_mobile/widgets/create_order/customization_footer.dart';
import 'package:aicos_mobile/widgets/create_order/product_customization_sheet.dart';
import 'package:aicos_mobile/widgets/home/responsive_two_column_wrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'quick actions use one column for large text without hiding actions',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> show(double scale) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const Scaffold(
              body: ResponsiveTwoColumnWrap(
                children: [
                  SizedBox(
                    key: ValueKey('first'),
                    height: 48,
                    child: Text('Gọi món'),
                  ),
                  SizedBox(
                    key: ValueKey('second'),
                    height: 48,
                    child: Text('Thanh toán'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await show(1);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('first'))).dy,
        tester.getTopLeft(find.byKey(const ValueKey('second'))).dy,
      );
      await show(2);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('second'))).dy,
        greaterThan(
          tester.getBottomLeft(find.byKey(const ValueKey('first'))).dy,
        ),
      );
      expect(find.text('Gọi món'), findsOneWidget);
      expect(find.text('Thanh toán'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cashier action widths stay valid in narrow or zero constraints',
    (tester) async {
      for (final width in [0.0, 1.0, 200.0, 360.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: CashierQuickActions(
                      transferEnabled: true,
                      onTables: () {},
                      onTakeaway: () {},
                      onShift: () {},
                      onHistory: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        if (width >= 200) expect(find.byType(OutlinedButton), findsNWidgets(6));
      }
    },
  );

  testWidgets(
    'rotating a large-text customization keeps quantity and save accessible',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      CartItem? saved;
      final product = const MockProductRepository().products.first;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ProductCustomizationSheet(
                      product: product,
                      allowedToppings: const MockProductRepository().toppings,
                      onSave: (value) => saved = value,
                    ),
                  ),
                  child: const Text('Chọn món'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Chọn món'));
      await tester.pumpAndSettle();
      final increase = find.descendant(
        of: find.byType(ProductCustomizationFooter),
        matching: find.byIcon(Icons.add),
      );
      final scrollable = find
          .descendant(
            of: find.byType(AdaptiveSheetBody),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(increase, 180, scrollable: scrollable);
      await Scrollable.ensureVisible(tester.element(increase), alignment: .5);
      await tester.pumpAndSettle();
      expect(increase.hitTestable(), findsOneWidget);
      await tester.tap(increase);
      await tester.tap(increase);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Thêm vào giỏ');
      await tester.scrollUntilVisible(save, 120, scrollable: scrollable);
      await tester.ensureVisible(save);
      expect(save.hitTestable(), findsOneWidget);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved?.quantity, 3);
      expect(saved?.product.id, product.id);
      expect(tester.takeException(), isNull);
    },
  );
}
