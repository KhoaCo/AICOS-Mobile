import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:aicos_mobile/controllers/create_order_controller.dart';

import 'package:aicos_mobile/controllers/main_option_selection.dart';
import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_product_catalog_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show authResponse;

void main() {
  test(
    'leaving menu while HTTP is pending does not notify a disposed controller',
    () async {
      final pending = Completer<http.Response>();
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient(
            (request) async => request.url.path.endsWith('/login')
                ? authResponse()
                : pending.future,
          ),
        ),
      );
      await identity.login('cashier', 'secret');
      final controller = CreateOrderController(
        products: MainProductCatalogRepository(identity, 'branch-id'),
      );
      final loading = controller.loadCatalog();
      controller.dispose();
      pending.complete(jsonResponse(menu()));
      await loading;
    },
  );

  test(
    'Barista uses Kitchen contract but cannot create counter orders; 403 keeps login',
    () async {
      var updates = 0;
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'Barista');
            }
            if (request.method == 'PUT') {
              updates++;
              expect(jsonDecode(request.body), {'status': 'Brewing'});
              return jsonResponse({'id': 'ticket-1'});
            }
            return jsonResponse({}, 403);
          }),
        ),
      );
      await identity.login('barista', 'secret');
      final repo = MainOperationsRepository(identity);
      await repo.updateKitchen('ticket-1', 'Brewing');
      expect(updates, 1);
      await expectLater(
        repo.createOrder(
          branchId: 'branch-id',
          requestId: 'request',
          items: [
            {'productId': 'product-1', 'quantity': 1},
          ],
        ),
        throwsA(isA<AuthenticationException>()),
      );
      await expectLater(
        repo.payments('order-1', 'branch-id'),
        throwsA(isA<AuthenticationException>()),
      );
      expect(identity.user, isNotNull);
    },
  );

  test(
    'conditional Kitchen update checks capability and sends the observed cycle',
    () async {
      var writes = 0;
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'Barista');
            }
            if (request.url.path.endsWith('/staff/capabilities')) {
              return jsonResponse({'conditionalTicketUpdatesVersion': 1});
            }
            if (request.method == 'PUT') {
              writes++;
              expect(jsonDecode(request.body), {
                'status': 'Brewing',
                'expectedStatus': 'Pending',
                'expectedRemakeCount': 2,
              });
              return jsonResponse({'id': 'ticket-1'});
            }
            return jsonResponse({}, 404);
          }),
        ),
      );
      await identity.login('barista', 'secret');
      await MainOperationsRepository(identity).updateKitchen(
        'ticket-1',
        'Brewing',
        expectedStatus: 'Pending',
        expectedRemakeCount: 2,
      );
      expect(writes, 1);
    },
  );

  test(
    'old Kitchen backend fails closed before conditional mutation',
    () async {
      var writes = 0;
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'Barista');
            }
            if (request.method == 'PUT') writes++;
            return jsonResponse({}, 404);
          }),
        ),
      );
      await identity.login('barista', 'secret');
      await expectLater(
        MainOperationsRepository(identity).updateKitchen(
          'ticket-1',
          'Brewing',
          expectedStatus: 'Pending',
          expectedRemakeCount: 0,
        ),
        throwsA(isA<AuthenticationException>()),
      );
      expect(writes, 0);
    },
  );

  test(
    'stale Kitchen response is shown without retrying the mutation',
    () async {
      var writes = 0;
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) {
              return authResponse(role: 'Barista');
            }
            if (request.url.path.endsWith('/staff/capabilities')) {
              return jsonResponse({'conditionalTicketUpdatesVersion': 1});
            }
            writes++;
            return jsonResponse({'errorCode': 'ticket.stale'}, 409);
          }),
        ),
      );
      await identity.login('barista', 'secret');
      await expectLater(
        MainOperationsRepository(identity).updateKitchen(
          'ticket-1',
          'Brewing',
          expectedStatus: 'Pending',
          expectedRemakeCount: 0,
        ),
        throwsA(
          isA<MainBackendException>().having(
            (error) => error.message,
            'message',
            contains('Phiếu pha chế đã thay đổi'),
          ),
        ),
      );
      expect(writes, 1);
    },
  );

  test(
    'real floor plan contract preserves arbitrary area and out-of-service state',
    () async {
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) return authResponse();
            expect(request.headers['Authorization'], 'Bearer test-access');
            expect(request.url.queryParameters['branchId'], 'branch-id');
            return jsonResponse(floorPlan());
          }),
        ),
      );
      await identity.login('cashier', 'secret');
      final areas = await MainOperationsRepository(
        identity,
      ).floorPlan('branch-id');
      expect(areas.single.name, 'Sân vườn phía Đông');
      expect(areas.single.tables.last.canOrder, isFalse);
      expect(areas.single.tables.last.statusLabel, 'Ngừng phục vụ');
    },
  );

  test(
    'branch price, dynamic categories, all option cardinality and dependency rules',
    () async {
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient(
            (request) async => request.url.path.endsWith('/login')
                ? authResponse()
                : jsonResponse(menu()),
          ),
        ),
      );
      await identity.login('cashier', 'secret');
      final catalog = await MainProductCatalogRepository(
        identity,
        'branch-id',
      ).load();
      final product = catalog.products.single;
      expect(product.price, 12000);
      expect(product.categoryName, 'Món đặc biệt');
      expect(product.supportsSugar, isFalse);
      final choice = MainOptionSelection(product);
      expect(choice.selected, {'m'});
      choice.toggle(product.optionGroups.first, 'l');
      choice.toggle(product.optionGroups.last, 'extra-1');
      expect(choice.error, isNull);
      final item = CartItem(
        id: '',
        product: product,
        size: product.sizes.first,
        quantity: 2,
        toppings: const [],
        backendOptionIds: choice.selected.toList(),
      );
      expect(item.unitPrice, 20000);
      expect(item.totalPrice, 40000);
      expect(item.selectedOptionIds.toSet(), {'l', 'extra-1'});
      choice.toggle(product.optionGroups.first, 'm');
      expect(choice.selected, {'m'}); // dependent topping was removed
      choice.toggle(product.optionGroups.first, 'm');
      expect(choice.selected, {'m'}); // required choice cannot be unchecked
      expect(choice.error, isNull);
      expect(MainOptionSelection(product, const []).error, isNotNull);
    },
  );

  test(
    'new POST only after capability check, stable key, IDs/options, never client price',
    () async {
      final calls = <String>[];
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) return authResponse();
            calls.add('${request.method} ${request.url.path}');
            if (request.url.path.endsWith('/capabilities')) {
              return jsonResponse(counterCapabilities);
            }
            expect(request.headers['Idempotency-Key'], 'stable-request-key');
            final body = jsonDecode(request.body) as Map;
            expect(body['type'], 'DineIn');
            expect(body['tableId'], 'table-1');
            expect(body['tableQrToken'], 'test-table-reference');
            expect(body.containsKey('amount'), isFalse);
            expect((body['items'] as List).single, {
              'productId': 'product-1',
              'quantity': 1,
              'optionIds': ['l'],
            });
            return jsonResponse(mainOrder(), 201);
          }),
        ),
      );
      await identity.login('cashier', 'secret');
      final order = await MainOperationsRepository(identity).createOrder(
        branchId: 'branch-id',
        requestId: 'stable-request-key',
        table: MainDiningTable.fromJson(diningTable()),
        items: [
          {
            'productId': 'product-1',
            'quantity': 1,
            'optionIds': ['l'],
          },
        ],
      );
      expect(order.amount, 20000);
      expect(calls, [
        'GET /api/v1/orders/staff/capabilities',
        'POST /api/v1/orders/',
      ]);
    },
  );

  test(
    'old Ordering runtime blocks create rather than silently ignoring new contract',
    () async {
      var posts = 0;
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) return authResponse();
            if (request.method == 'POST') posts++;
            return jsonResponse({}, 404);
          }),
        ),
      );
      await identity.login('cashier', 'secret');
      await expectLater(
        MainOperationsRepository(identity).createOrder(
          branchId: 'branch-id',
          requestId: 'request',
          items: [
            {'productId': 'product-1', 'quantity': 1},
          ],
        ),
        throwsA(isA<AuthenticationException>()),
      );
      expect(posts, 0);
    },
  );

  test(
    'Cashier cannot call Barista mutation; payments use read-only list',
    () async {
      final paths = <String>[];
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            if (request.url.path.endsWith('/login')) return authResponse();
            paths.add(request.url.path);
            expect(request.method, 'GET');
            expect(request.url.queryParameters['orderId'], 'order-1');
            return jsonResponse([]);
          }),
        ),
      );
      await identity.login('cashier', 'secret');
      final repo = MainOperationsRepository(identity);
      await expectLater(
        repo.updateKitchen('ticket-1', 'Brewing'),
        throwsA(isA<AuthenticationException>()),
      );
      await repo.payments('order-1', 'branch-id');
      expect(paths, ['/api/v1/payments/transactions/']);
    },
  );
}
