import 'dart:convert';

import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/api_table_detail_repository.dart';
import 'package:aicos_mobile/services/authenticated_api_client.dart';
import 'package:aicos_mobile/services/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('maps session orders into read-only table detail data', () async {
    final repository = ApiTableDetailRepository(
      initialTable: TableModel(
        id: 'table-1',
        code: 'S01',
        area: TableArea.groundFloor,
        areaName: 'Tầng trệt',
        status: TableStatus.occupied,
        seatCount: 4,
        description: 'Phiên phục vụ đang mở',
        activeSessionId: 'session-1',
        startedAt: DateTime(2026, 10, 23, 14, 15),
        hasActiveGuestSession: true,
      ),
      client: _client((request) async {
        expect(request.url.path, '/api/v1/orders/');
        expect(request.url.queryParameters['sessionId'], 'session-1');
        return _jsonResponse({
          'sessionId': 'session-1',
          'orders': [
            {
              'id': 'order-1',
              'orderCode': 'BK-9001',
              'orderType': 'DINE_IN',
              'status': 'PENDING',
              'sessionId': 'session-1',
              'pickupTime': null,
              'subtotal': 45000.0,
              'totalAmount': 45000.0,
              'createdAt': '2026-10-23T14:20:00',
              'items': [
                {
                  'id': 'item-1',
                  'variantId': 'variant-1',
                  'productName': 'Phin sữa đá',
                  'variantName': 'M',
                  'quantity': 1,
                  'unitPrice': 35000.0,
                  'status': 'PREPARING',
                  'note': 'Ít ngọt',
                  'options': [
                    {
                      'optionId': 'option-1',
                      'name': 'Hạt sen',
                      'extraPrice': 10000.0,
                    },
                  ],
                  'createdByUserId': 'user-1',
                },
              ],
            },
          ],
        });
      }),
    );

    await repository.refresh();

    expect(repository.loadError, isNull);
    expect(repository.supportsMutations, isFalse);
    final order = repository.table.orders.single;
    expect(order.code, '#BK-9001');
    expect(order.barStatus, BarOrderStatus.preparing);
    expect(order.amount, 45000);
    expect(order.items.single.unitPrice, 45000);
    expect(order.items.single.options, 'Size M · Hạt sen');
    expect(order.items.single.note, 'Ít ngọt');
  });
}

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

http.Response _jsonResponse(Object body) => http.Response(
  jsonEncode(body),
  200,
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
