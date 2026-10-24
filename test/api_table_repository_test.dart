import 'dart:convert';

import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/api_table_repository.dart';
import 'package:aicos_mobile/services/authenticated_api_client.dart';
import 'package:aicos_mobile/services/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('maps backend table areas, states and active sessions', () async {
    final repository = _repository((request) async {
      expect(request.url.path, '/api/v1/tables/map');
      return http.Response(
        jsonEncode({
          'branchId': 'branch-1',
          'areas': [
            {
              'id': 'area-1',
              'name': 'Tầng trệt',
              'sortOrder': 1,
              'tables': [
                {
                  'id': 'table-1',
                  'tableNumber': 'S01',
                  'capacity': 4,
                  'status': 'OCCUPIED',
                  'activeSession': {
                    'id': 'session-1',
                    'status': 'OPEN',
                    'openedAt': '2026-10-23T14:15:00',
                  },
                },
              ],
            },
          ],
        }),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await repository.refresh();

    expect(repository.loadError, isNull);
    expect(repository.tables, hasLength(1));
    final table = repository.tables.single;
    expect(table.id, 'table-1');
    expect(table.code, 'S01');
    expect(table.area, TableArea.groundFloor);
    expect(table.areaName, 'Tầng trệt');
    expect(table.status, TableStatus.occupied);
    expect(table.activeSessionId, 'session-1');
    expect(table.hasActiveGuestSession, isTrue);
    expect(table.guestCount, 0);
  });

  test('marks a cleaning table available and refreshes the map', () async {
    var mapCalls = 0;
    final repository = _repository((request) async {
      if (request.url.path.endsWith('/cleaned')) {
        expect(request.method, 'POST');
        return http.Response('{}', 200);
      }
      mapCalls++;
      return _jsonResponse(
        _singleTableMap(status: mapCalls == 1 ? 'CLEANING' : 'AVAILABLE'),
      );
    });

    await repository.refresh();
    final updated = await repository.markCleaningComplete('S04');

    expect(updated, isTrue);
    expect(mapCalls, 2);
    expect(repository.findByCode('S04')?.status, TableStatus.vacant);
  });

  test(
    'exposes a retryable error without replacing existing map data',
    () async {
      var succeeds = true;
      final repository = _repository((_) async {
        if (!succeeds) {
          return http.Response(
            jsonEncode({'detail': 'Table service is unavailable.'}),
            503,
          );
        }
        return _jsonResponse(_singleTableMap(status: 'AVAILABLE'));
      });

      await repository.refresh();
      succeeds = false;
      await repository.refresh();

      expect(repository.tables, hasLength(1));
      expect(repository.loadError, 'Table service is unavailable.');
      expect(repository.isLoading, isFalse);
    },
  );
}

ApiTableRepository _repository(
  Future<http.Response> Function(http.Request request) handler,
) {
  final now = DateTime.utc(2026, 10, 23, 10);
  final tokenStore = _MemoryTokenStore(
    AuthTokens(
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      accessTokenExpiresAt: now.add(const Duration(hours: 1)),
      refreshTokenExpiresAt: now.add(const Duration(days: 7)),
    ),
  );
  return ApiTableRepository(
    client: AuthenticatedApiClient(
      baseUrl: 'http://localhost:8080',
      tokenStore: tokenStore,
      client: MockClient(handler),
      now: () => now,
    ),
  );
}

String _singleTableMap({required String status}) => jsonEncode({
  'branchId': 'branch-1',
  'areas': [
    {
      'id': 'area-1',
      'name': 'Tầng trệt',
      'sortOrder': 1,
      'tables': [
        {
          'id': 'table-4',
          'tableNumber': 'S04',
          'capacity': 2,
          'status': status,
          'activeSession': null,
        },
      ],
    },
  ],
});

http.Response _jsonResponse(String body) => http.Response(
  body,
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
