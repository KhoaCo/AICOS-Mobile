import 'dart:convert';

import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/indoor_map_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/customer/indoor_map_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/screens/customer/indoor_map_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'customer_test_support.dart';
import 'main_customer_fixtures.dart';

// R7: the map of a branch for a guest, read from the public floor plan of the real Backend (areas = floors, tables on the grid the manager
// set). The server gives no facilities, no occupancy and no version, and the map never pretends it does. Fake Backend only.

Map<String, dynamic> _table(String code, int? x, int? y) => {
  'tableCode': code,
  'capacity': 4,
  'positionX': x,
  'positionY': y,
};

Map<String, dynamic> _plan({List<Map<String, dynamic>>? areas}) => {
  'branchId': branchQ3,
  'areas':
      areas ??
      [
        {
          'id': 'a0000000-0000-4000-8000-000000000001',
          'name': 'Tầng trệt',
          'sortOrder': 0,
          'tables': [
            _table('T01', 0, 0),
            _table('T02', 1, 0),
            _table('T03', 0, 1),
            _table('T04', 1, 1),
            _table('T05', null, null),
          ],
        },
        {
          'id': 'a0000000-0000-4000-8000-000000000002',
          'name': 'Sân vườn',
          'sortOrder': 1,
          'tables': [_table('G1', 3, 2)],
        },
        {
          'id': 'a0000000-0000-4000-8000-000000000003',
          'name': 'Khu chưa đặt bàn',
          'sortOrder': 2,
          'tables': [_table('X1', null, null)],
        },
      ],
};

Map<String, dynamic> _facility(
  String type,
  int x,
  int y, {
  int w = 1,
  int h = 1,
  String? note,
}) => {
  'type': type,
  'positionX': x,
  'positionY': y,
  'width': w,
  'height': h,
  'note': note,
};

/// Toilets and a cashier beside two tables; a zone over them; two things the app must leave out (a kind it does not know, a size of zero);
/// a second area that has only stairs; a third with nothing it can draw.
Map<String, dynamic> _planWithFacilities() => _plan(
  areas: [
    {
      'id': 'a0000000-0000-4000-8000-000000000001',
      'name': 'Tầng trệt',
      'sortOrder': 0,
      'tables': [_table('T1', 0, 0), _table('T2', 1, 0)],
      'facilities': [
        _facility('Wc', 3, 0, h: 2, note: 'Cạnh cầu thang'),
        _facility('Cashier', 0, 2),
        _facility('AirConditioned', 0, 0, w: 2, h: 2),
        _facility('Jacuzzi', 2, 2),
        _facility('Bar', 2, 2, w: 0),
      ],
    },
    {
      'id': 'a0000000-0000-4000-8000-000000000002',
      'name': 'Gác',
      'sortOrder': 1,
      'tables': <Map<String, dynamic>>[],
      'facilities': [_facility('Stairs', 5, 5)],
    },
    {
      'id': 'a0000000-0000-4000-8000-000000000003',
      'name': 'Kho',
      'sortOrder': 2,
      'tables': [_table('K1', null, null)],
      'facilities': [_facility('Jacuzzi', 1, 1)],
    },
  ],
);

class _Server {
  _Server({this.status = 200, Object? body}) : body = body ?? _plan();
  int status;
  Object? body;
  final requests = <http.Request>[];

  MockClient client() => MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (path == '/api/v1/identity/branches/active') {
      return jsonOk(branchesJson());
    }
    if (RegExp(
      r'^/api/v1/tables/public/branches/[^/]+/floor-plan$',
    ).hasMatch(path)) {
      return http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json'},
      );
    }
    // No table ordering on this server: the capabilities route does not exist (404), which is an answer, so the app does not ask again.
    if (path == '/api/v1/orders/qr/capabilities') {
      return jsonOk({'errorCode': 'not_found'}, 404);
    }
    return jsonOk({'errorCode': 'test.unexpected_request'}, 418);
  });
}

MainCustomerRepository _repo(_Server server) => MainCustomerRepository(
  MainBackendClient(
    baseUrl: Uri.parse('http://gateway.test'),
    client: server.client(),
  ),
  tenantCode: 'aicos-cashier-local',
);

Future<CustomerHub> _hub(_Server server) async {
  final hub = CustomerHub(repository: _repo(server));
  addTearDown(hub.dispose);
  await hub.start();
  hub.context.selectBranch(
    hub.context.branches.firstWhere((b) => b.id == branchQ3),
  );
  return hub;
}

TableSession _seat(String code, {String area = 'Tầng trệt'}) => TableSession(
  id: 's1',
  branchId: branchQ3,
  tableCode: code,
  floorId: '',
  floorLabel: area,
  zoneLabel: '',
);

/// The table squares carry their own spoken label; find them by it.
Finder _labelled(Pattern label) => find.byWidgetPredicate((widget) {
  if (widget is! Semantics) return false;
  final text = widget.properties.label;
  if (text == null) return false;
  return label is RegExp ? label.hasMatch(text) : text == label;
});

void main() {
  group('the repository reads the public floor plan', () {
    test(
      'one anonymous GET; areas become floors; tables stand on the grid; unplaced tables are not drawn; an area with none placed is still a floor',
      () async {
        final server = _Server();
        final layout = (await _repo(server).indoorLayout(branchQ3))!;
        final get = server.requests.single;
        expect(
          '${get.method} ${get.url.path}',
          'GET /api/v1/tables/public/branches/$branchQ3/floor-plan',
        );
        expect(
          get.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('authorization')),
        );
        expect(
          get.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('x-table-session')),
        );

        expect(layout.branchId, branchQ3);
        expect(layout.floors.map((f) => f.label), [
          'Tầng trệt',
          'Sân vườn',
          'Khu chưa đặt bàn',
        ]);
        expect(layout.floors.last.tables, isEmpty);
        final ground = layout.floors.first;
        expect(ground.id, 'a0000000-0000-4000-8000-000000000001');
        expect(ground.tables.map((t) => t.code), ['T01', 'T02', 'T03', 'T04']);
        expect(
          [for (final t in ground.tables) (t.x, t.y)],
          [(.25, .25), (.75, .25), (.25, .75), (.75, .75)],
          reason: 'cell centres over the grid that is used, never a guess',
        );
        expect(ground.aspectRatio, 1);
        expect(ground.tableByCode('T05'), isNull);
        final garden = layout.floors[1];
        expect([(garden.tables.single.x, garden.tables.single.y)], [(.5, .5)]);
        expect(ground.facilities, isEmpty);
        expect(layout.occupancyKnown, isFalse);
        expect(layout.versioned, isFalse);
      },
    );

    test(
      'the shape of the floor follows the grid but stays readable',
      () async {
        List<Map<String, dynamic>> area(String name, int cols, int rows) => [
          {
            'id': 'a0000000-0000-4000-8000-0000000000${cols}0',
            'name': name,
            'sortOrder': 0,
            'tables': [
              for (var x = 0; x < cols; x++)
                for (var y = 0; y < rows; y++) _table('C$x$y', x + 5, y + 7),
            ],
          },
        ];
        final thin = (await _repo(
          _Server(body: _plan(areas: area('Hẹp', 2, 5))),
        ).indoorLayout(branchQ3))!;
        expect(thin.floors.single.aspectRatio, .75);
        expect(
          (
            thin.floors.single.tables.first.x,
            thin.floors.single.tables.first.y,
          ),
          (.25, .1),
          reason: 'the grid starts at its own first cell, not at 0',
        );
        final wide = (await _repo(
          _Server(body: _plan(areas: area('Rộng', 9, 2))),
        ).indoorLayout(branchQ3))!;
        expect(wide.floors.single.aspectRatio, 1.6);
      },
    );

    test(
      'an area with no placed table is an empty floor; a branch with no plan is "no map" and not an error',
      () async {
        expect(
          (await _repo(
            _Server(
              body: _plan(
                areas: [
                  {
                    'id': 'a0000000-0000-4000-8000-000000000001',
                    'name': 'Tầng trệt',
                    'sortOrder': 0,
                    'tables': [_table('T05', null, null)],
                  },
                ],
              ),
            ),
          ).indoorLayout(branchQ3))!.floors.single.tables,
          isEmpty,
        );
        expect(
          await _repo(
            _Server(status: 404, body: {'errorCode': 'not_found'}),
          ).indoorLayout(branchQ3),
          isNull,
        );
      },
    );

    test(
      'refusals, server errors and unreadable answers become one honest message',
      () async {
        for (final status in [401, 403]) {
          await expectLater(
            _repo(_Server(status: status, body: {})).indoorLayout(branchQ3),
            throwsA(
              isA<CustomerApiException>().having(
                (e) => e.message,
                'message',
                'Máy chủ chưa cho phép xem bản đồ.',
              ),
            ),
          );
        }
        await expectLater(
          _repo(
            _Server(status: 500, body: {'message': 'boom'}),
          ).indoorLayout(branchQ3),
          throwsA(isA<CustomerApiException>()),
        );
        await expectLater(
          _repo(
            _Server(body: {'areas': 'not a list of areas'}),
          ).indoorLayout(branchQ3),
          throwsA(isA<CustomerApiException>()),
        );
        await expectLater(
          _repo(
            _Server(
              body: {
                'areas': [
                  {
                    'id': 'a',
                    'name': 'Tầng',
                    'tables': [
                      {'tableCode': 7, 'positionX': 1, 'positionY': 1},
                    ],
                  },
                ],
              },
            ),
          ).indoorLayout(branchQ3),
          throwsA(isA<CustomerApiException>()),
        );
      },
    );

    test(
      'places saved by the website editor (layout units, 40 a cell) are read as cells',
      () async {
        final layout = (await _repo(
          _Server(
            body: _plan(
              areas: [
                {
                  'id': 'a0000000-0000-4000-8000-000000000004',
                  'name': 'Tầng 4',
                  'sortOrder': 3,
                  'tables': [_table('T1', 40, 0), _table('T2', 120, 0)],
                },
              ],
            ),
          ),
        ).indoorLayout(branchQ3))!;
        final floor = layout.floors.single;
        expect([for (final t in floor.tables) t.x], [.5 / 3, 2.5 / 3]);
        expect(floor.aspectRatio, 1.6);
      },
    );

    test('a branch id is encoded so it can never change the path', () async {
      final server = _Server(status: 404, body: {});
      await _repo(server).indoorLayout('x/../y');
      expect(
        server.requests.single.url.path,
        '/api/v1/tables/public/branches/x%2F..%2Fy/floor-plan',
      );
    });

    test('the map is on for browsing and for table ordering alike', () {
      expect(const CustomerCapabilities.browseOnly().map, isTrue);
      expect(const CustomerCapabilities.tableOrdering().map, isTrue);
      expect(const CustomerCapabilities().map, isFalse);
    });
  });

  group('facilities (toilets, bar, cashier, stairs, entrance, zones)', () {
    test(
      'become places on the same grid as the tables, and the grid grows to hold them',
      () async {
        final layout = (await _repo(
          _Server(body: _planWithFacilities()),
        ).indoorLayout(branchQ3))!;
        expect(layout.floors.map((f) => f.label), ['Tầng trệt', 'Gác', 'Kho']);
        final ground = layout.floors.first;
        // the used grid is 4 columns (the toilet is in column 3) by 3 rows (the cashier is in row 2)
        expect(ground.aspectRatio, closeTo(4 / 3, 1e-9));
        expect(
          ground.facilities.map((f) => f.type),
          [FacilityType.wc, FacilityType.cashier, FacilityType.aircon],
          reason:
              'a kind the app does not know and a size of zero are left out',
        );
        final wc = ground.facilities.first;
        expect([wc.x, wc.y, wc.w, wc.h], [.75, 0, .25, 2 / 3]);
        expect(wc.note, 'Cạnh cầu thang');
        final cashier = ground.facilities[1];
        expect(
          [cashier.x, cashier.y, cashier.w, cashier.h],
          [0, 2 / 3, .25, 1 / 3],
        );
        expect(cashier.note, isNull);
        expect(
          (ground.tables.first.x, ground.tables.first.y),
          (.125, 1 / 6),
          reason: 'tables use the same grid',
        );

        final attic = layout.floors[1];
        expect(attic.tables, isEmpty);
        expect(attic.facilities.single.type, FacilityType.stairs);
        expect(layout.floors.last.tables, isEmpty);
        expect(layout.floors.last.facilities, isEmpty);
      },
    );

    test(
      'a plan that gives no facilities at all is the plan of tables only',
      () async {
        final layout = (await _repo(_Server()).indoorLayout(branchQ3))!;
        expect(layout.floors.every((f) => f.facilities.isEmpty), isTrue);
      },
    );
  });

  group(
    '"you are here" with the real Backend (the table gives only its area name)',
    () {
      test(
        'finds the floor by the area name and the table by its code',
        () async {
          final hub = await _hub(_Server());
          hub.context.session = _seat('T03');
          final map = IndoorMapController(hub.repository, hub.context);
          await map.load();
          expect(map.floor!.label, 'Tầng trệt');
          expect(map.youAreHere.kind, YouAreHereKind.found);
          expect(map.youAreHere.table!.code, 'T03');
        },
      );

      test(
        'opens on the floor of the table, and says so when the table is on another floor',
        () async {
          final hub = await _hub(_Server());
          hub.context.session = _seat('G1', area: 'Sân vườn');
          final map = IndoorMapController(hub.repository, hub.context);
          await map.load();
          expect(map.floor!.label, 'Sân vườn');
          expect(map.youAreHere.kind, YouAreHereKind.found);
          map.selectFloor('a0000000-0000-4000-8000-000000000001');
          expect(map.youAreHere.kind, YouAreHereKind.otherFloor);
        },
      );

      test(
        'a table nobody placed gets a message, not a guessed marker; no seat means no marker',
        () async {
          final hub = await _hub(_Server());
          hub.context.session = _seat('T05');
          final map = IndoorMapController(hub.repository, hub.context);
          await map.load();
          expect(map.youAreHere.kind, YouAreHereKind.missingPosition);

          hub.context.session = null;
          expect(map.youAreHere.kind, YouAreHereKind.none);
        },
      );
    },
  );

  group('the screen', () {
    Future<void> open(WidgetTester tester, CustomerHub hub) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: IndoorMapScreen(key: UniqueKey(), hub: hub),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'draws every table the same and claims nothing about use, facilities or a version',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final hub = await _hub(_Server());
        hub.context.session = _seat('T02');
        await open(tester, hub);
        expect(find.text('Bản đồ quán'), findsOneWidget);
        expect(find.text('Tầng trệt'), findsWidgets);
        expect(find.text('Sân vườn'), findsOneWidget);
        expect(find.text('Khu chưa đặt bàn'), findsOneWidget);
        expect(_labelled('Bàn T01'), findsOneWidget);
        expect(_labelled('Bàn T02, bạn đang ở đây'), findsOneWidget);
        expect(_labelled(RegExp('còn trống|đang sử dụng')), findsNothing);
        expect(find.text('Bàn trống'), findsNothing);
        expect(find.text('Đang sử dụng'), findsNothing);
        expect(find.text('Khu máy lạnh'), findsNothing);
        expect(find.textContaining('phiên bản'), findsNothing);
        expect(find.textContaining('chỉ để tham khảo'), findsOneWidget);
        expect(find.text('Tầng này chưa có dữ liệu tiện ích.'), findsOneWidget);
        expectNoFlutterError(tester);
      },
    );

    testWidgets(
      'draws the facilities, names them in the legend, and a tap on one says where it is',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final hub = await _hub(_Server(body: _planWithFacilities()));
        await open(tester, hub);
        expect(find.byKey(const ValueKey('legend-wc')), findsOneWidget);
        expect(find.byKey(const ValueKey('legend-cashier')), findsOneWidget);
        expect(find.byKey(const ValueKey('legend-aircon')), findsOneWidget);
        expect(find.byKey(const ValueKey('legend-bar')), findsNothing);
        expect(find.text('Tầng này chưa có dữ liệu tiện ích.'), findsNothing);
        expect(find.text('Khu máy lạnh'), findsWidgets);
        expect(_labelled('Nhà vệ sinh, Cạnh cầu thang'), findsOneWidget);
        expect(_labelled('Thu ngân'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('legend-wc')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            'Nhà vệ sinh: 1 vị trí được đánh dấu trên bản đồ',
          ),
          findsOneWidget,
        );
        expectNoFlutterError(tester);
      },
    );

    testWidgets(
      'a branch without a map says so, and a server error can be retried',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final none = await _hub(_Server(status: 404, body: {}));
        await open(tester, none);
        expect(find.text('Chưa có bản đồ'), findsOneWidget);

        final server = _Server(status: 500, body: {'message': 'boom'});
        final failing = await _hub(server);
        await open(tester, failing);
        expect(find.text('Chưa có bản đồ'), findsNothing);
        server
          ..status = 200
          ..body = _plan();
        await tester.tap(find.text('Thử lại'));
        await tester.pumpAndSettle();
        expect(find.text('Sân vườn'), findsOneWidget);
      },
    );

    for (final (name, size) in customerViewports) {
      for (final scale in customerTextScales) {
        testWidgets('the real map fits at $name, text x$scale', (tester) async {
          setViewport(tester, size, scale: scale);
          final hub = await _hub(_Server());
          hub.context.session = _seat('T04');
          await open(tester, hub);
          expect(_labelled('Bàn T04, bạn đang ở đây'), findsOneWidget);
          expectNoFlutterError(tester);
        });
      }
    }
  });
}
