import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/main_product_catalog_repository.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/create_order/customization_options.dart';
import 'package:aicos_mobile/widgets/create_order/product_customization_sheet.dart';
import 'package:aicos_mobile/widgets/create_order/topping_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'main_identity_repository_test.dart' show repository, authResponse;

Future<Product> apiProduct({
  int? toppingLimit = 1,
  bool expandedToppings = false,
}) async {
  Map<String, dynamic> option(
    String id,
    String name, {
    int price = 0,
    bool selected = false,
    String? requires,
  }) => {
    'id': id,
    'name': name,
    'priceDelta': price,
    'isDefault': selected,
    'requiresOptionId': requires,
  };
  Map<String, dynamic> group(
    String id,
    String kind,
    List<Map<String, dynamic>> options, {
    bool multiple = false,
  }) => {
    'id': id,
    'name': id,
    'kind': kind,
    'selectionType': multiple ? 'Multiple' : 'Single',
    'isRequired': !multiple,
    'maxSelections': multiple ? toppingLimit : 1,
    'options': options,
  };
  final identity = repository(
    MockClient((request) async {
      if (request.url.path.endsWith('/login')) return authResponse();
      return jsonResponse({
        'branchId': 'branch-id',
        'categories': [
          {
            'id': 'coffee',
            'name': 'Cà phê',
            'products': [
              {
                'id': 'api-coffee',
                'name': 'Bạc xỉu API',
                'price': 32000,
                'description': 'Tên món từ server',
                'isAvailable': true,
                'tags': ['drink'],
                'optionGroups': [
                  group('size', 'Size', [
                    option('m', 'M', selected: true),
                    option('l', 'L', price: 5000),
                  ]),
                  group('sugar', 'Sugar', [
                    option('s100', '100%', selected: true),
                    option('s50', '50%'),
                  ]),
                  group('ice', 'Ice', [
                    option('normal', 'Bình thường', selected: true),
                    option('less', 'Ít đá'),
                  ]),
                  group('topping', 'Topping', [
                    option('foam', 'Kem sữa', price: 3000, requires: 'l'),
                    option('pearl', 'Trân châu', price: 7000),
                    if (expandedToppings) ...[
                      option('pudding', 'Pudding trứng', price: 8000),
                      option('jelly', 'Thạch trái cây', price: 7000),
                      option('aloe', 'Nha đam', price: 7000),
                      option('lotus', 'Hạt sen', price: 10000),
                      option('white', 'Trân châu trắng', price: 7000),
                      option('coconut', 'Thạch dừa', price: 7000),
                    ],
                  ], multiple: true),
                ],
              },
            ],
          },
        ],
      });
    }),
  );
  await identity.login('cashier', 'test-password');
  return (await MainProductCatalogRepository(
    identity,
    'branch-id',
  ).load()).products.single;
}

Future<void> showSheet(
  WidgetTester tester,
  Product product,
  ValueChanged<CartItem> save, {
  CartItem? initial,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.white,
              builder: (sheetContext) => ProductCustomizationSheet(
                product: product,
                allowedToppings: const [],
                initialItem: initial,
                onSave: (item) {
                  save(item);
                  Navigator.pop(sheetContext);
                },
              ),
            ),
            child: const Text('Chọn món'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Chọn món'));
  await tester.pumpAndSettle();
}

Finder toppingCheck(String id) => find.descendant(
  of: find.byKey(ValueKey('topping:$id')),
  matching: find.byType(Checkbox),
);

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'expanded API toppings allow more than two and survive cart edit',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final product = await apiProduct(
        toppingLimit: null,
        expandedToppings: true,
      );
      for (final width in [360.0, 393.0, 430.0]) {
        tester.view.physicalSize = Size(width, 900);
        CartItem? saved;
        await showSheet(tester, product, (item) => saved = item);
        await tapVisible(tester, find.text('Topping & Thêm món'));
        expect(
          find.text('8 lựa chọn · Chọn nhiều loại theo sở thích'),
          findsOneWidget,
        );
        for (final id in ['pearl', 'pudding', 'jelly', 'aloe']) {
          await tapVisible(tester, toppingCheck(id));
        }
        expect(find.text('4 topping (+29.000đ)'), findsOneWidget);
        await tapVisible(tester, find.text('Thêm vào giỏ'));
        expect(
          saved!.backendOptionIds,
          containsAll(['pearl', 'pudding', 'jelly', 'aloe']),
        );
        expect(saved!.unitPrice, 61000);
        final original = saved!;
        await showSheet(
          tester,
          product,
          (item) => saved = item,
          initial: original,
        );
        await tapVisible(tester, find.text('Topping & Thêm món'));
        await tapVisible(tester, toppingCheck('jelly'));
        await tapVisible(tester, find.text('Lưu thay đổi'));
        expect(saved!.backendOptionIds, isNot(contains('jelly')));
        expect(saved!.unitPrice, 54000);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('food and fixed combo do not gain fake size or topping choices', (
    tester,
  ) async {
    final drink = await apiProduct();
    for (final isCombo in [false, true]) {
      final product = Product(
        id: isCombo ? 'combo' : 'food',
        name: isCombo ? 'Combo Bạc xỉu + Hotdog' : 'Bánh mì hotdog',
        category: ProductCategory.other,
        price: isCombo ? 55000 : 29000,
        description: 'Dữ liệu menu hệ thống',
        icon: '🥪',
        available: true,
        sizes: const [ProductSize(name: 'Theo thực đơn', extraPrice: 0)],
        allowedToppingIds: const [],
        backendOptions: true,
        optionGroups: isCombo
            ? drink.optionGroups
                  .where(
                    (group) =>
                        group.kind == ProductOptionGroupKind.sugar ||
                        group.kind == ProductOptionGroupKind.ice,
                  )
                  .toList()
            : const [],
      );
      CartItem? saved;
      await showSheet(tester, product, (item) => saved = item);
      expect(find.byType(CustomizationSizeSelector), findsNothing);
      expect(find.text('Topping & Thêm món'), findsNothing);
      expect(find.text('Lượng đường'), isCombo ? findsOneWidget : findsNothing);
      expect(find.text('Ghi chú cho Bar pha chế'), findsOneWidget);
      await tapVisible(tester, find.text('Thêm vào giỏ'));
      expect(saved!.unitPrice, product.price);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets(
    'API sheet reuses original size cards, accordions and topping list at Android widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final product = await apiProduct();
      expect(product.optionGroups.map((g) => g.kind), [
        ProductOptionGroupKind.size,
        ProductOptionGroupKind.sugar,
        ProductOptionGroupKind.ice,
        ProductOptionGroupKind.topping,
      ]);
      for (final width in [360.0, 393.0, 430.0]) {
        tester.view.physicalSize = Size(width, 900);
        CartItem? saved;
        await showSheet(tester, product, (item) => saved = item);
        expect(find.text('Chọn Kích Cỡ (Size)'), findsOneWidget);
        expect(find.byType(CustomizationSizeSelector), findsOneWidget);
        expect(find.byType(CustomizationOptionAccordion), findsNWidgets(3));
        expect(find.byType(FilterChip), findsNothing);
        expect(find.text('100% (Tiêu chuẩn)'), findsNothing);
        await tapVisible(tester, find.text('Size L'));
        await tapVisible(tester, find.text('Lượng đường'));
        await tapVisible(tester, find.text('50%').last);
        await tapVisible(tester, find.text('Lượng đá'));
        await tapVisible(tester, find.text('Ít đá').last);
        await tapVisible(tester, find.text('Topping & Thêm món'));
        expect(find.byType(ProductToppingSelector), findsOneWidget);
        await tapVisible(tester, toppingCheck('foam'));
        final note = find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.hintText ==
                  'Ví dụ: Kem để riêng, làm nóng, ít sữa...',
        );
        await tester.ensureVisible(note);
        await tester.enterText(note, 'Kem để riêng');
        await tester.pump();
        await tapVisible(tester, find.text('Thêm vào giỏ'));
        expect(
          saved!.selectedOptionIds,
          containsAll(['l', 's50', 'less', 'foam']),
        );
        expect(
          saved!.unitPrice,
          40000,
        ); // Size delta is charged once, by option ID.
        expect(saved!.note, 'Kem để riêng');
        expect(tester.takeException(), isNull, reason: '$width');
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'restored UI respects dependency/max selection and removes invalid dependent topping',
    (tester) async {
      final product = await apiProduct();
      CartItem? saved;
      await showSheet(tester, product, (item) => saved = item);
      await tapVisible(tester, find.text('Topping & Thêm món'));
      expect(tester.widget<Checkbox>(toppingCheck('foam')).onChanged, isNull);
      await tapVisible(tester, find.text('Size L'));
      await tapVisible(tester, toppingCheck('foam'));
      expect(tester.widget<Checkbox>(toppingCheck('pearl')).onChanged, isNull);
      await tester.drag(find.byType(ListView).first, const Offset(0, 600));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Size M'));
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(toppingCheck('foam')).value, isFalse);
      expect(tester.widget<Checkbox>(toppingCheck('foam')).onChanged, isNull);
      await tapVisible(tester, find.text('Thêm vào giỏ'));
      expect(saved!.selectedOptionIds, containsAll(['m', 's100', 'normal']));
      expect(saved!.selectedOptionIds, isNot(contains('foam')));
      expect(saved!.unitPrice, 32000);
    },
  );

  testWidgets(
    'editing retains server option IDs and uses original save footer',
    (tester) async {
      final product = await apiProduct();
      final initial = CartItem(
        id: 'cart-id',
        product: product,
        size: product.sizes.first,
        quantity: 2,
        toppings: const [],
        note: 'Ghi chú cũ',
        backendOptionIds: const ['l', 's50', 'less', 'foam'],
      );
      CartItem? saved;
      await showSheet(
        tester,
        product,
        (item) => saved = item,
        initial: initial,
      );
      expect(find.text('Lưu thay đổi'), findsOneWidget);
      await tapVisible(tester, find.text('Lưu thay đổi'));
      expect(saved!.id, 'cart-id');
      expect(saved!.quantity, 2);
      expect(
        saved!.selectedOptionIds,
        unorderedEquals(initial.selectedOptionIds),
      );
      expect(saved!.totalPrice, 80000);
    },
  );
}
