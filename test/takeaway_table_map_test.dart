import 'dart:async';

import 'package:aicos_mobile/controllers/main_staff_controller.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/takeaway_map_entry.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/create_order_screen.dart';
import 'package:aicos_mobile/screens/main_staff_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/tables/main_table_map_view.dart';
import 'package:aicos_mobile/widgets/tables/takeaway_map_section.dart';
import 'package:aicos_mobile/widgets/tables/takeaway_map_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart'
    show repository, authResponse, userJson;

MainOrder takeaway(String id, {String status = 'Pending'}) =>
    MainOrder.fromJson({
      ...mainOrder(),
      'id': id,
      'orderCode': 'REAL-$id',
      'type': 'Takeaway',
      'status': status,
    });

void main() {
  test('late takeaway page after logout cannot repopulate the map', () async {
    final response = Completer<http.Response>();
    final started = Completer<void>();
    final identity = repository(
      MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/login')) return authResponse();
        if (path.endsWith('/floor-plan')) return jsonResponse(floorPlan());
        if (path.endsWith('/sessions')) return jsonResponse([]);
        if (path.endsWith('/takeaway-summary')) return jsonResponse({}, 404);
        if (path.endsWith('/capabilities')) {
          return jsonResponse(counterCapabilities);
        }
        if (path == '/api/v1/orders/') {
          if (request.url.queryParameters['offset'] == '0') {
            return jsonResponse([
              for (var i = 0; i < 30; i++)
                {...mainOrder(), 'id': 'order-$i', 'type': 'Takeaway'},
            ]);
          }
          started.complete();
          return response.future;
        }
        throw StateError('Unexpected endpoint $path');
      }),
    );
    await identity.login('cashier', 'test');
    final controller = MainStaffController(MainOperationsRepository(identity))
      ..branchId = 'branch-id';
    addTearDown(controller.dispose);
    await controller.load(1);
    final pending = controller.loadMoreTakeaway();
    await started.future;
    controller.clear();
    response.complete(
      jsonResponse([
        {...mainOrder(), 'type': 'Takeaway'},
      ]),
    );
    await pending;
    expect(controller.takeawayOrders, isEmpty);
    expect(controller.takeawayLoading, isFalse);
    expect(controller.branchId, isNull);
  });

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('takeaway area has one tile per active order at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      MainOrder? opened;
      final orders = [
        takeaway('one'),
        takeaway('two', status: 'Ready'),
        takeaway('closed', status: 'Completed'),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: MainTableMapView(
              areas: jsonObjects(
                floorPlan()['areas'],
              ).map(MainTableArea.fromJson).toList(),
              sessions: const [],
              branchName: 'Test',
              takeawayOrders: orders,
              onTable: (_) {},
              onTakeaway: () {},
              onCreateTakeaway: () {},
              onTakeawayOrder: (o) => opened = o,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TakeawayMapTile), findsNothing);
      await tester.ensureVisible(find.text('Mang về'));
      await tester.tap(find.text('Mang về'));
      await tester.pumpAndSettle();
      expect(find.byType(TakeawayMapTile), findsNWidgets(2));
      expect(find.text('MV01'), findsOneWidget);
      expect(find.text('MV02'), findsOneWidget);
      expect(find.text('REAL-closed'), findsNothing);
      expect(find.text('S01'), findsNothing);
      await tester.enterText(find.byType(TextField), 'MV02');
      await tester.pumpAndSettle();
      expect(find.text('REAL-one'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('takeaway-order-two')));
      expect(opened?.id, 'two');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'MV labels survive refresh and large text without changing real IDs',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget preview(List<MainOrder> orders) => MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: TakeawayMapSection(
              orders: orders.map(TakeawayMapEntry.main).toList(),
              onCreate: () {},
              onOrder: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpWidget(preview([takeaway('one'), takeaway('two')]));
      await tester.pumpAndSettle();
      await tester.pumpWidget(preview([takeaway('new'), takeaway('two')]));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('takeaway-order-two')),
          matching: find.text('MV02'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('takeaway-order-new')),
          matching: find.text('MV01'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'vacant API table opens order screen without creating an order or session',
    (tester) async {
      tester.view.physicalSize = const Size(393, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final writes = <String>[];
      final identity = repository(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/login')) return authResponse();
          if (request.method != 'GET') writes.add(path);
          if (path.endsWith('/me')) return jsonResponse(userJson());
          if (path.endsWith('/branches/branch-id')) {
            return jsonResponse({'id': 'branch-id', 'name': 'Test'});
          }
          if (path.endsWith('/floor-plan')) return jsonResponse(floorPlan());
          if (path.endsWith('/sessions')) return jsonResponse([]);
          if (path.endsWith('/capabilities')) {
            return jsonResponse(counterCapabilities);
          }
          if (path.endsWith('/menu')) return jsonResponse(menu());
          if (path == '/api/v1/orders/') return jsonResponse([]);
          if (path.endsWith('/takeaway-summary')) return jsonResponse({}, 404);
          throw StateError('Unexpected endpoint $path');
        }),
      );
      await identity.login('cashier', 'test');
      final controller = MainStaffController(
        MainOperationsRepository(identity),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainStaffScreen(controller: controller, initialIndex: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('+ Tạo đơn'));
      await tester.tap(find.text('+ Tạo đơn'));
      await tester.pumpAndSettle();
      final screen = tester.widget<CreateOrderScreen>(
        find.byType(CreateOrderScreen),
      );
      expect(screen.mainTable?.id, 'table-1');
      expect(find.text('Chi tiết bàn S01'), findsNothing);
      expect(writes, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'takeaway paging uses raw offset and refreshes duplicate IDs, preserving order tab',
    () async {
      final offsets = <String?>[];
      var failMore = true;
      final identity = repository(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/login')) return authResponse();
          if (path.endsWith('/floor-plan')) return jsonResponse(floorPlan());
          if (path.endsWith('/sessions')) return jsonResponse([]);
          if (path.endsWith('/takeaway-summary')) return jsonResponse({}, 404);
          if (path.endsWith('/capabilities')) {
            return jsonResponse(counterCapabilities);
          }
          if (path == '/api/v1/orders/') {
            expect(request.url.queryParameters['type'], 'Takeaway');
            final offset = request.url.queryParameters['offset'];
            offsets.add(offset);
            if (offset == '0') {
              return jsonResponse([
                for (var i = 0; i < 30; i++)
                  {...mainOrder(), 'id': 'order-$i', 'type': 'Takeaway'},
              ]);
            }
            if (failMore) return jsonResponse({}, 500);
            return jsonResponse([
              {
                ...mainOrder(),
                'id': 'order-0',
                'type': 'Takeaway',
                'status': 'Ready',
              },
              {...mainOrder(), 'id': 'order-30', 'type': 'Takeaway'},
            ]);
          }
          throw StateError('Unexpected endpoint $path');
        }),
      );
      await identity.login('cashier', 'test');
      final controller = MainStaffController(MainOperationsRepository(identity))
        ..branchId = 'branch-id';
      addTearDown(controller.dispose);
      await controller.load(1);
      expect(controller.takeawayHasMore, isTrue);
      await controller.loadMoreTakeaway();
      expect(controller.takeawayError, isNotNull);
      expect(controller.takeawayOrders.length, 30);
      failMore = false;
      await controller.loadMoreTakeaway();
      expect(offsets, ['0', '30', '30']);
      expect(controller.takeawayOrders.length, 31);
      expect(controller.takeawayOrders.first.status, 'Ready');
      expect(controller.takeawayHasMore, isFalse);
      expect(controller.takeawayError, isNull);
      expect(controller.orders, isEmpty);
      controller.clear();
      expect(controller.takeawayOrders, isEmpty);
    },
  );
}
