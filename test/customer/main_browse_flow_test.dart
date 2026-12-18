import 'dart:async';

import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:aicos_mobile/widgets/customer/product_thumb.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'customer_test_support.dart';
import 'main_customer_fixtures.dart';

CustomerHub _mainHub(MockClient client) => CustomerHub(
  repository: MainCustomerRepository(
    MainBackendClient(
      baseUrl: Uri.parse('http://gateway.test'),
      client: client,
    ),
    tenantCode: 'aicos-cashier-local',
  ),
);

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  // The page is a lazy list: a row far down is not built until it is scrolled near.
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Home shows real branches, no Demo UI, best sellers, no fake ordering/bell/cart',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final log = RequestLog();
      final hub = _mainHub(publicApi(log));
      await pumpShell(tester, hub);
      expect(find.text('AICOS Hồ Con Rùa'), findsOneWidget);
      expect(find.text('DEMO'), findsNothing);
      // Món nổi bật: the branch best sellers (UC-54); this server has none, so the first dishes of the menu are shown.
      await tester.scrollUntilVisible(
        find.text('Món nổi bật'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Món nổi bật'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-ordering-unavailable')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('home-scan-card')), findsNothing);
      expect(find.byKey(const ValueKey('home-bell')), findsNothing);
      expect(find.byKey(const ValueKey('home-cart')), findsNothing);
      expect(hub.demo, isNull);
      // The map is public: a branch with no floor plan says "no map yet" (the fake server answers 404), it does not claim the feature is off.
      await _tapKey(tester, 'util-map');
      expect(find.text('Chưa có bản đồ'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tapKey(tester, 'util-promo');
      expect(find.textContaining('Ưu đãi chưa khả dụng'), findsOneWidget);
      await tester.tap(find.text('Đã hiểu'));
      await tester.pumpAndSettle();
      // Browsing reads the public endpoints once each (branches, the brand list the web's shop list also reads, menu); the only other
      // request is the question "what can the server do?". This server has no such endpoint (404), so the app stays browse-only, does not
      // ask again and never calls a table endpoint.
      expect(
        log.lines,
        [
          'GET /api/v1/orders/qr/capabilities',
          'GET /api/v1/identity/branches/active?tenantCode=aicos-cashier-local',
          'GET /api/v1/identity/public/brands',
          'GET /api/v1/menu/public/branches/$branchQ3/menu',
          'GET /api/v1/orders/recommendations?branchId=$branchQ3&limit=8',
          'GET /api/v1/tables/public/branches/$branchQ3/floor-plan',
        ],
        reason:
            'browse reads the public data once, plus the capability check; the map is read only when it is opened',
      );
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'Menu: dynamic categories, search, no sold-out badge, add is honestly unavailable',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = _mainHub(publicApi(RequestLog()));
      await pumpShell(tester, hub, tab: CustomerTab.menu);
      expect(find.text('Thực đơn của AICOS Hồ Con Rùa'), findsOneWidget);
      for (final label in ['Tất cả', 'Cà phê', 'Trà trái cây']) {
        expect(
          find.widgetWithText(ChoiceChip, label),
          findsOneWidget,
          reason: label,
        );
      }
      expect(find.text('Tạm hết'), findsNothing);
      expect(find.byKey(const ValueKey('product-p1')), findsOneWidget);
      await _tapKey(tester, 'category-cat-tea');
      expect(find.byKey(const ValueKey('product-p4')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-p1')), findsNothing);
      await _tapKey(tester, 'category-all');
      await tester.enterText(
        find.byKey(const ValueKey('menu-search')),
        'ca phe muoi',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('product-p2')), findsOneWidget);
      expect(find.byKey(const ValueKey('product-p1')), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('menu-search')), '');
      await tester.pumpAndSettle();
      // the picture area decodes the data URL and ignores a relative path
      expect(find.byType(Image), findsWidgets);
      await _tapKey(tester, 'product-p1');
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Đặt món bằng QR chưa khả dụng'),
        findsOneWidget,
      );
      expect(find.text('Quét QR tại bàn để đặt món'), findsNothing);
      expect(hub.orders.cart, isEmpty);
      expect(hub.orders.pendingSelection, isNull);
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'Other tabs say "chưa khả dụng" per section; contact data never invented',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = _mainHub(publicApi(RequestLog()));
      await pumpShell(tester, hub);
      for (final (tab, title) in [
        (CustomerTab.scan, 'Quét QR chưa khả dụng'),
        (CustomerTab.orders, 'Đơn hàng chưa khả dụng'),
        (CustomerTab.notifications, 'Thông báo chưa khả dụng'),
      ]) {
        await tapTab(tester, tab);
        expect(find.text(title), findsOneWidget, reason: title);
      }
      await tapTab(tester, CustomerTab.profile);
      expect(find.byKey(const ValueKey('profile-demo-panel')), findsNothing);
      await _tapKey(tester, 'profile-login');
      expect(
        find.textContaining('Đăng nhập khách hàng chưa khả dụng'),
        findsOneWidget,
      );
      await tester.tap(find.text('Đã hiểu'));
      await tester.pumpAndSettle();
      await tapTab(tester, CustomerTab.home);
      await _tapKey(tester, 'util-support');
      expect(find.text('028 3930 0000'), findsOneWidget);
      expect(find.text('1900 8888'), findsNothing);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      // a branch without phone/hours shows "Chưa cập nhật" instead of a hard-coded hotline
      hub.context.selectBranch(hub.context.branches[1]);
      await tester.pumpAndSettle();
      await _tapKey(tester, 'util-support');
      expect(find.text('Chưa cập nhật'), findsWidgets);
      expect(find.text('1900 8888'), findsNothing);
    },
  );

  testWidgets('Switching branch loads that branch menu', (tester) async {
    setViewport(tester, const Size(390, 844));
    final log = RequestLog();
    final menus = {
      branchQ3: menuJson(branchQ3),
      branchQ1: {
        'branchId': branchQ1,
        'categories': [
          {
            'id': 'cat-new',
            'name': 'Món riêng chi nhánh 1',
            'products': [product('q1p', 'Món chỉ có ở Nguyễn Huệ')],
          },
        ],
      },
    };
    final hub = _mainHub(publicApi(log, menus: menus));
    await pumpShell(tester, hub, tab: CustomerTab.menu);
    expect(find.byKey(const ValueKey('product-p1')), findsOneWidget);
    hub.context.selectBranch(hub.context.branches[1]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('product-q1p')), findsOneWidget);
    expect(find.byKey(const ValueKey('product-p1')), findsNothing);
    expect(
      find.widgetWithText(ChoiceChip, 'Món riêng chi nhánh 1'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ChoiceChip, 'Cà phê'), findsNothing);
    expect(log.lines.where((l) => l.contains('/menu')), [
      'GET /api/v1/menu/public/branches/$branchQ3/menu',
      'GET /api/v1/menu/public/branches/$branchQ1/menu',
    ]);
  });

  test(
    'a late menu response of the previous branch never overwrites the current one',
    () async {
      final slow = Completer<http.Response>();
      final log = RequestLog();
      final hub = _mainHub(
        publicApi(
          log,
          override: (request) {
            if (request.url.path.endsWith('/branches/active')) {
              return Future.value(jsonOk(branchesJson()));
            }
            if (request.url.path.contains(branchQ3)) return slow.future;
            return Future.value(
              jsonOk({
                'branchId': branchQ1,
                'categories': [
                  {
                    'id': 'c',
                    'name': 'C',
                    'products': [product('q1p', 'Món Nguyễn Huệ')],
                  },
                ],
              }),
            );
          },
        ),
      );
      unawaited(hub.start());
      for (var i = 0; i < 20 && hub.context.branch == null; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(hub.context.branch?.id, branchQ3);
      hub.context.selectBranch(hub.context.branches[1]);
      for (var i = 0; i < 20 && hub.catalog.products.isEmpty; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(hub.catalog.products.single.id, 'q1p');
      slow.complete(jsonOk(menuJson(branchQ3)));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        hub.catalog.products.single.id,
        'q1p',
        reason: 'stale Q3 menu was ignored',
      );
      expect(hub.catalog.status, LoadStatus.ready);
    },
  );

  testWidgets(
    'Errors show their own retry: branches fail then recover, menu fails then recovers',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      var branchesFail = true;
      var menuFail = true;
      final hub = _mainHub(
        publicApi(
          RequestLog(),
          override: (request) async {
            // This server has no table ordering (404 = an answer), so the failures below are only about branches and menu.
            if (request.url.path.endsWith('/qr/capabilities')) {
              return jsonOk({'errorCode': 'not_found'}, 404);
            }
            if (request.url.path.endsWith('/branches/active')) {
              return branchesFail
                  ? http.Response('x', 500)
                  : jsonOk(branchesJson());
            }
            return menuFail
                ? http.Response('x', 503)
                : jsonOk(menuJson(branchQ3));
          },
        ),
      );
      await pumpShell(tester, hub);
      expect(find.text('Chưa tải được dữ liệu'), findsOneWidget);
      expect(find.textContaining('Hệ thống đang gặp sự cố'), findsOneWidget);
      branchesFail = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.text('AICOS Hồ Con Rùa'), findsOneWidget);
      await tapTab(tester, CustomerTab.menu);
      expect(find.text('Chưa tải được dữ liệu'), findsOneWidget);
      menuFail = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('product-p1')), findsOneWidget);
    },
  );

  group('ProductThumb pictures', () {
    Product withImage(String? url) => Product(
      id: 'i',
      name: 'Ảnh',
      category: ProductCategory.other,
      price: 1000,
      description: '',
      icon: '☕',
      available: true,
      sizes: const [],
      allowedToppingIds: const [],
      imageUrl: url,
    );

    test('only base64 image data URLs of sane size decode', () {
      expect(ProductThumb.decodeDataUrl(tinyPngDataUrl), isNotNull);
      expect(ProductThumb.decodeDataUrl(null), isNull);
      expect(ProductThumb.decodeDataUrl('data:text/html;base64,PGI+'), isNull);
      expect(ProductThumb.decodeDataUrl('data:image/png;utf8,abc'), isNull);
      expect(ProductThumb.decodeDataUrl('data:image/png;base64,@@@'), isNull);
      expect(
        ProductThumb.decodeDataUrl('data:image/png;base64,${'A' * 600000}'),
        isNull,
      );
      expect(ProductThumb.isWebUrl('https://cdn.example.test/a.png'), isTrue);
      for (final bad in [
        '/uploads/a.png',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'ftp://x/y.png',
        '',
      ]) {
        expect(ProductThumb.isWebUrl(bad), isFalse, reason: bad);
      }
    });

    for (final (name, url, hasImage) in [
      ('valid data URL', tinyPngDataUrl, true),
      ('broken data URL', 'data:image/png;base64,@@@', false),
      ('relative path', '/uploads/a.png', false),
      ('unsafe scheme', 'javascript:alert(1)', false),
      ('no picture', null, false),
    ]) {
      testWidgets('$name → ${hasImage ? 'image' : 'emoji tile'}', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(body: ProductThumb(product: withImage(url))),
          ),
        );
        await tester.pump();
        expect(find.byType(Image), hasImage ? findsOneWidget : findsNothing);
        if (!hasImage) expect(find.text('☕'), findsOneWidget);
      });
    }
  });

  // Responsive matrix for the real-Backend browse mode: long names, many products, large text.
  for (final (name, size) in customerViewports) {
    for (final scale in customerTextScales) {
      testWidgets('Main browse fits at $name, text x$scale', (tester) async {
        setViewport(tester, size, scale: scale);
        final previous = FlutterError.onError!;
        FlutterError.onError = (details) {
          debugPrint('LAYOUT[$name x$scale]: ${details.toString()}');
          previous(details);
        };
        addTearDown(() => FlutterError.onError = previous);
        final hub = _mainHub(
          publicApi(
            RequestLog(),
            menus: {branchQ3: menuJson(branchQ3, extraProducts: 30)},
          ),
        );
        await pumpShell(tester, hub);
        for (final tab in CustomerTab.values) {
          await tapTab(tester, tab);
          expectNoFlutterError(tester);
        }
        await tapTab(tester, CustomerTab.home);
        await _tapKey(tester, 'branch-chip');
        expectNoFlutterError(tester);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        await tapTab(tester, CustomerTab.menu);
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('product-p2')),
          200,
          scrollable: find
              .descendant(
                of: find.byKey(const PageStorageKey('customer-menu')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await _tapKey(tester, 'product-p2');
        expectNoFlutterError(tester);
      });
    }
  }
}
