import 'dart:convert';

import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/api_order_repository.dart';
import 'package:aicos_mobile/repositories/api_table_repository.dart';
import 'package:aicos_mobile/services/authenticated_api_client.dart';
import 'package:aicos_mobile/services/token_store.dart';
import 'package:aicos_mobile/services/request_id_generator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('generates request ids in UUID v4 format', () {
    final first = RequestIdGenerator.next();
    final second = RequestIdGenerator.next();
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );

    expect(first, matches(pattern));
    expect(second, matches(pattern));
    expect(second, isNot(first));
  });

  test(
    'opens a table session then creates a dine-in order with backend ids',
    () async {
      var sessionOpened = false;
      var orderRequests = 0;
      final client = _client((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/tables/map')) {
          return _jsonResponse(_tableMap(occupied: sessionOpened));
        }
        if (request.url.path.endsWith('/tables/sessions')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['tableId'], '11111111-1111-1111-1111-111111111111');
          sessionOpened = true;
          return _jsonResponse({
            'id': '22222222-2222-2222-2222-222222222222',
          }, statusCode: 201);
        }
        if (request.url.path == '/api/v1/orders/') {
          orderRequests++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['orderType'], 'DINE_IN');
          expect(body['sessionId'], '22222222-2222-2222-2222-222222222222');
          final item = (body['items'] as List).single as Map<String, dynamic>;
          expect(item['variantId'], '33333333-3333-3333-3333-333333333333');
          expect(item['optionIds'], [
            '44444444-4444-4444-4444-444444444444',
            '55555555-5555-5555-5555-555555555555',
          ]);
          return _jsonResponse({
            'id': body['requestId'],
            'orderCode': 'BK-9001',
          }, statusCode: 201);
        }
        fail('Unexpected request: ${request.method} ${request.url.path}');
      });
      final tables = ApiTableRepository(client: client);
      await tables.refresh();
      final repository = ApiOrderRepository(client: client, tables: tables);

      final result = await repository.submit(
        tableCode: 'S01',
        guestCount: 2,
        items: [_cartItem()],
        requestId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      );

      expect(result.orderCode, '#BK-9001');
      expect(result.tableCode, 'S01');
      expect(orderRequests, 1);
      expect(tables.findByCode('S01')?.activeSessionId, isNotNull);
    },
  );
}

CartItem _cartItem() {
  const sugar = Topping(
    id: '44444444-4444-4444-4444-444444444444',
    name: '50%',
    price: 0,
    maxQuantity: 1,
  );
  const topping = Topping(
    id: '55555555-5555-5555-5555-555555555555',
    name: 'Hạt sen',
    price: 10000,
    maxQuantity: 1,
  );
  const product = Product(
    id: 'product-1',
    name: 'Phin sữa đá',
    category: ProductCategory.coffee,
    price: 35000,
    description: '',
    icon: '☕',
    available: true,
    sizes: [
      ProductSize(
        id: '33333333-3333-3333-3333-333333333333',
        name: 'S',
        extraPrice: 0,
      ),
    ],
    allowedToppingIds: ['55555555-5555-5555-5555-555555555555'],
    supportsIce: false,
    optionGroups: [
      ProductOptionGroup(
        id: 'sugar-group',
        name: 'Lượng đường',
        minSelect: 1,
        maxSelect: 1,
        options: [sugar],
        kind: ProductOptionGroupKind.sugar,
      ),
      ProductOptionGroup(
        id: 'topping-group',
        name: 'Topping',
        minSelect: 0,
        maxSelect: 5,
        options: [topping],
        kind: ProductOptionGroupKind.topping,
      ),
    ],
  );
  return const CartItem(
    id: 'cart-1',
    product: product,
    size: ProductSize(
      id: '33333333-3333-3333-3333-333333333333',
      name: 'S',
      extraPrice: 0,
    ),
    sugar: '50%',
    quantity: 1,
    toppings: [CartTopping(topping: topping, quantity: 1)],
  );
}

Map<String, dynamic> _tableMap({required bool occupied}) => {
  'branchId': 'branch-1',
  'areas': [
    {
      'id': 'area-1',
      'name': 'Tầng trệt',
      'sortOrder': 1,
      'tables': [
        {
          'id': '11111111-1111-1111-1111-111111111111',
          'tableNumber': 'S01',
          'capacity': 4,
          'status': occupied ? 'OCCUPIED' : 'AVAILABLE',
          'activeSession': occupied
              ? {
                  'id': '22222222-2222-2222-2222-222222222222',
                  'status': 'OPEN',
                  'openedAt': '2026-10-23T14:15:00',
                }
              : null,
        },
      ],
    },
  ],
};

AuthenticatedApiClient _client(
  Future<http.Response> Function(http.Request request) handler,
) {
  final now = DateTime.utc(2026, 10, 23, 10);
  return AuthenticatedApiClient(
    baseUrl: 'http://localhost:8080',
    tokenStore: _MemoryTokenStore(
      AuthTokens(
        accessToken: 'access-token',
        refreshToken: 'refresh-token',
        accessTokenExpiresAt: now.add(const Duration(hours: 1)),
        refreshTokenExpiresAt: now.add(const Duration(days: 7)),
      ),
    ),
    client: MockClient(handler),
    now: () => now,
  );
}

http.Response _jsonResponse(Object body, {int statusCode = 200}) =>
    http.Response(
      jsonEncode(body),
      statusCode,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

class _MemoryTokenStore implements TokenStore {
  _MemoryTokenStore(this.tokens);

  AuthTokens? tokens;

  @override
  Future<void> clear() async => tokens = null;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> save(AuthTokens value) async => tokens = value;
}
