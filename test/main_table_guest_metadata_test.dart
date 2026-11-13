import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_table_detail_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show repository, authResponse;

void main() {
  for (final fixture in <({String? note, int expected})>[
    (note: 'Số khách thông báo: 8', expected: 8),
    (note: 'Số khách thông báo: 0', expected: 0),
    (note: 'Ghi chú Số khách thông báo: 9', expected: 0),
    (note: null, expected: 0),
  ]) {
    test(
      'table guest count uses persisted note, not capacity: ${fixture.note}',
      () async {
        final identity = repository(
          MockClient((request) async {
            final path = request.url.path;
            if (path.endsWith('/login')) return authResponse();
            expect(request.method, 'GET');
            if (path.contains('/dining-tables/')) {
              return jsonResponse(diningTable(status: 'Occupied'));
            }
            if (path.endsWith('/sessions')) {
              return jsonResponse([
                {
                  'id': 'session-1',
                  'tableId': 'table-1',
                  'tableCode': 'S01',
                  'openedAtUtc': '2026-11-13T07:00:00Z',
                  'due': 12000,
                },
              ]);
            }
            if (path.endsWith('/bill')) {
              return jsonResponse({
                'total': 12000,
                'due': 12000,
                'orders': [
                  {
                    ...mainOrder(),
                    'orderId': 'order-1',
                    'cashierId': 'staff-1',
                  },
                ],
              });
            }
            if (path.endsWith('/display-names')) {
              return jsonResponse([
                {'id': 'staff-1', 'fullName': 'Nguyễn Thùy Linh'},
              ]);
            }
            if (path == '/api/v1/orders/order-1') {
              return jsonResponse({
                ...mainOrder(),
                'tableId': 'table-1',
                'note': fixture.note,
              });
            }
            throw StateError('Unexpected request $path');
          }),
        );
        await identity.login('cashier', 'test');
        final details = MainTableDetailRepository(
          MainOperationsRepository(identity),
          MainDiningTable.fromJson(diningTable()),
        );
        addTearDown(details.dispose);
        await details.refresh();
        expect(details.loadError, isNull);
        expect(details.table.guestCount, fixture.expected);
        expect(details.table.orders.single.orderedBy, 'Nguyễn Thùy Linh');
        expect(
          details.table.servedBy,
          isNull,
        ); // Creator is not the assigned server.
      },
    );
  }

  test(
    'unavailable optional order note does not hide table rounds or fake guests',
    () async {
      final identity = repository(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/login')) return authResponse();
          if (path.contains('/dining-tables/')) {
            return jsonResponse(diningTable(status: 'Occupied'));
          }
          if (path.endsWith('/sessions')) {
            return jsonResponse([
              {
                'id': 'session-1',
                'tableId': 'table-1',
                'tableCode': 'S01',
                'openedAtUtc': '2026-11-13T07:00:00Z',
                'due': 12000,
              },
            ]);
          }
          if (path.endsWith('/bill')) {
            return jsonResponse({
              'total': 12000,
              'due': 12000,
              'orders': [
                {
                  ...mainOrder(),
                  'orderId': 'order-1',
                  'cashierId': 'other-staff',
                },
              ],
            });
          }
          if (path.endsWith('/display-names')) return jsonResponse([]);
          return jsonResponse({}, 503);
        }),
      );
      await identity.login('cashier', 'test');
      final details = MainTableDetailRepository(
        MainOperationsRepository(identity),
        MainDiningTable.fromJson(diningTable()),
      );
      addTearDown(details.dispose);
      await details.refresh();
      expect(details.loadError, isNull);
      expect(details.table.orders, hasLength(1));
      expect(details.table.guestCount, 0);
      expect(details.table.orders.single.orderedBy, 'Chưa có tên nhân viên');
      expect(
        details.table.orders.single.orderedBy,
        isNot(contains('other-staff')),
      );
    },
  );
}
