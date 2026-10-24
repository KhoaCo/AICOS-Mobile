import 'dart:convert';

import 'package:aicos_mobile/repositories/api_staff_operations_repository.dart';
import 'package:aicos_mobile/repositories/api_table_repository.dart';
import 'package:aicos_mobile/services/authenticated_api_client.dart';
import 'package:aicos_mobile/services/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('loads table metrics and preparation queue from backend APIs', () async {
    final client = _client((request) async {
      expect(request.headers['Authorization'], 'Bearer access-token');
      if (request.url.path == '/api/v1/tables/map') {
        return _jsonResponse({
          'areas': [
            {
              'id': 'area-1',
              'name': 'Tầng trệt',
              'tables': [
                {
                  'id': 'table-1',
                  'tableNumber': 'S01',
                  'capacity': 4,
                  'status': 'OCCUPIED',
                  'activeSession': {
                    'id': 'session-1',
                    'openedAt': '2026-10-24T10:00:00',
                  },
                },
              ],
            },
          ],
        });
      }
      expect(request.url.path, '/api/v1/kitchen/queue');
      return _jsonResponse({
        'branchId': 'branch-1',
        'orders': [
          {
            'id': 'order-1',
            'orderCode': 'BK-1001',
            'orderType': 'TAKEAWAY',
            'createdAt': '2026-10-24T10:15:00',
            'items': [
              {
                'id': 'item-1',
                'productName': 'Phin sữa đá',
                'variantName': 'M',
                'quantity': 2,
                'status': 'PREPARING',
                'note': 'Ít ngọt',
              },
            ],
          },
        ],
      });
    });
    final tables = ApiTableRepository(client: client);
    final operations = ApiStaffOperationsRepository(
      client: client,
      tables: tables,
    );

    await operations.refresh();

    expect(operations.loadError, isNull);
    expect(operations.occupiedTableCount, 1);
    expect(operations.totalTableCount, 1);
    expect(operations.supportsQrOrders, isFalse);
    expect(operations.supportsPaymentQueue, isFalse);
    final order = operations.barOrders.single;
    expect(order.orderCode, '#BK-1001');
    expect(order.status, 'Đang pha chế');
    expect(order.displayLocation, 'Mang về · Nhận tại quầy');
    expect(order.summary, '2× Phin sữa đá (M)');
  });
}

AuthenticatedApiClient _client(
  Future<http.Response> Function(http.Request request) handler,
) {
  final now = DateTime.utc(2026, 10, 24, 3);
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
