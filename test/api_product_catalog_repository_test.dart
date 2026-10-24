import 'dart:convert';

import 'package:aicos_mobile/models/order_creation_models.dart';
import 'package:aicos_mobile/repositories/api_product_catalog_repository.dart';
import 'package:aicos_mobile/services/authenticated_api_client.dart';
import 'package:aicos_mobile/services/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('maps variants and only exposes add-on options as toppings', () async {
    final repository = _repository((request) async {
      expect(request.url.path, '/api/v1/menu/catalog');
      return _jsonResponse({
        'branchId': 'branch-1',
        'categories': [
          {
            'id': 'category-1',
            'name': 'Cà phê',
            'sortOrder': 1,
            'products': [
              {
                'id': 'product-1',
                'name': 'Phin sữa đá',
                'description': 'Cà phê Robusta',
                'imageUrl': null,
                'variants': [
                  {'id': 'size-m', 'sizeName': 'M', 'price': 41000.0},
                  {'id': 'size-s', 'sizeName': 'S', 'price': 35000.0},
                ],
                'optionGroups': [
                  {
                    'id': 'sugar-group',
                    'name': 'Lượng đường',
                    'minSelect': 1,
                    'maxSelect': 1,
                    'options': [
                      {'id': 'sugar-50', 'name': '50%', 'extraPrice': 0.0},
                    ],
                  },
                  {
                    'id': 'topping-group',
                    'name': 'Topping thêm',
                    'minSelect': 0,
                    'maxSelect': 5,
                    'options': [
                      {
                        'id': 'option-sen',
                        'name': 'Hạt sen',
                        'extraPrice': 10000.0,
                      },
                    ],
                  },
                ],
              },
            ],
          },
        ],
      });
    });

    final catalog = await repository.load();

    expect(catalog.products, hasLength(1));
    final product = catalog.products.single;
    expect(product.category, ProductCategory.coffee);
    expect(product.price, 35000);
    expect(product.sizes.map((size) => size.name), ['S', 'M']);
    expect(product.sizes.map((size) => size.extraPrice), [0, 6000]);
    expect(product.supportsSugar, isTrue);
    expect(product.supportsIce, isFalse);
    expect(product.optionGroups, hasLength(2));
    expect(product.allowedToppingIds, ['option-sen']);
    expect(catalog.toppings.single.name, 'Hạt sen');
  });

  test('throws a localized API error when catalog request fails', () async {
    final repository = _repository(
      (_) async => _jsonResponse({
        'detail': 'Catalog tạm thời không khả dụng.',
      }, statusCode: 503),
    );

    await expectLater(
      repository.load(),
      throwsA(
        isA<ApiRequestException>().having(
          (error) => error.message,
          'message',
          'Catalog tạm thời không khả dụng.',
        ),
      ),
    );
  });
}

ApiProductCatalogRepository _repository(
  Future<http.Response> Function(http.Request request) handler,
) {
  final now = DateTime.utc(2026, 10, 23, 10);
  return ApiProductCatalogRepository(
    client: AuthenticatedApiClient(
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
    ),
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
