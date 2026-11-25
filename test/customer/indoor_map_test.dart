import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/indoor_map_controller.dart';
import 'package:aicos_mobile/models/customer/indoor_map_models.dart';
import 'package:aicos_mobile/repositories/customer/customer_demo_fixtures.dart';
import 'package:aicos_mobile/repositories/customer/demo_customer_repository.dart';
import 'package:aicos_mobile/screens/customer/indoor_map_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

class _NoMapRepository extends DemoCustomerRepository {
  _NoMapRepository() : super(clock: () => DateTime(2026, 11, 25));
  @override
  Future<IndoorLayout?> indoorLayout(String branchId) async => null;
}

Future<IndoorMapController> _controller([String? scanCode]) async {
  final hub = newTestHub();
  await hub.start();
  if (scanCode != null) {
    final outcome = await hub.context.scan(scanCode);
    if (outcome is ScanNeedsConfirm) hub.context.confirmScan(outcome);
  }
  final map = IndoorMapController(hub.repository, hub.context);
  await map.load();
  return map;
}

void main() {
  group('IndoorMapController', () {
    test(
      'without a scan there is no marker and the first floor is shown',
      () async {
        final map = await _controller();
        expect(map.floor?.id, 'f1');
        expect(map.youAreHere.kind, YouAreHereKind.none);
      },
    );

    test(
      'scanned table gets a marker on its own floor, other floors explain',
      () async {
        final map = await _controller('AICOS-DEMO-Q3-T14');
        expect(map.floor?.id, 'f2', reason: 'opens on the table floor');
        expect(map.youAreHere.kind, YouAreHereKind.found);
        expect(map.youAreHere.table?.code, 'T14');
        map.selectFloor('f1');
        expect(map.youAreHere.kind, YouAreHereKind.otherFloor);
        expect(map.youAreHere.table, isNull);
      },
    );

    test(
      'a table without position data shows a message, never a guessed marker',
      () async {
        final map = await _controller('AICOS-DEMO-PN-B09');
        expect(map.youAreHere.kind, YouAreHereKind.missingPosition);
        expect(map.youAreHere.table, isNull);
      },
    );

    test(
      'floors differ per branch and are not forced to have every facility',
      () async {
        final q3 = CustomerDemoFixtures.layoutFor('q3')!;
        final q1 = CustomerDemoFixtures.layoutFor('q1')!;
        expect(q3.floors, hasLength(3));
        expect(q1.floors, hasLength(1));
        expect(
          q3.floors[0].facilityTypes,
          containsAll([
            FacilityType.wc,
            FacilityType.bar,
            FacilityType.cashier,
            FacilityType.stairs,
            FacilityType.entrance,
            FacilityType.aircon,
          ]),
        );
        expect(q3.floors[1].facilityTypes, isNot(contains(FacilityType.bar)));
        expect(q3.floors[1].facilityTypes, contains(FacilityType.balcony));
        expect(q1.floors.single.facilityTypes, contains(FacilityType.outdoor));
        // every placed element stays inside the normalized plan
        for (final layout in ['q3', 'q1', 'pn']) {
          for (final floor in CustomerDemoFixtures.layoutFor(layout)!.floors) {
            for (final f in floor.facilities) {
              expect(
                f.x + f.w,
                lessThanOrEqualTo(1.0001),
                reason: '$layout ${f.type}',
              );
              expect(
                f.y + f.h,
                lessThanOrEqualTo(1.0001),
                reason: '$layout ${f.type}',
              );
            }
            for (final t in floor.tables) {
              expect(t.x, inInclusiveRange(0, 1));
              expect(t.y, inInclusiveRange(0, 1));
            }
          }
        }
      },
    );

    test(
      'selecting a floor resets zoom and drops a facility that floor lacks',
      () async {
        final map = await _controller();
        map.selectFacility(FacilityType.bar);
        map.zoomBy(2);
        map.selectFloor('f2');
        expect(map.selectedFacility, isNull);
        expect(map.scale, 1);
        map.selectFacility(FacilityType.wc);
        map.selectFacility(FacilityType.wc);
        expect(map.selectedFacility, isNull, reason: 'tapping again clears');
      },
    );

    test('zoom is limited to 1x..4x and reset returns to 1x', () async {
      final map = await _controller();
      expect(map.canZoomOut, isFalse);
      for (var i = 0; i < 10; i++) {
        map.zoomBy(IndoorMapController.zoomStep);
      }
      expect(map.scale, IndoorMapController.maxScale);
      expect(map.canZoomIn, isFalse);
      for (var i = 0; i < 10; i++) {
        map.zoomBy(1 / IndoorMapController.zoomStep);
      }
      expect(map.scale, IndoorMapController.minScale);
      map.zoomBy(2);
      map.resetZoom();
      expect(map.scale, 1);
    });
  });

  group('IndoorMapScreen', () {
    testWidgets('Home → map: floors, legend, zoom buttons and marker', (
      tester,
    ) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await pumpShell(tester, hub);
      await hub.context.scan('AICOS-DEMO-Q3-T05');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Bản đồ'));
      await tester.pumpAndSettle();
      expect(find.text('Bản đồ quán'), findsOneWidget);
      expect(find.byKey(const ValueKey('here-found')), findsOneWidget);
      expect(find.text('Bạn đang ở đây'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('legend-wc')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('facility-info')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('map-zoom-in')));
      await tester.pumpAndSettle();
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        closeTo(1.5, .01),
      );
      await tester.tap(find.byKey(const ValueKey('map-zoom-reset')));
      await tester.pumpAndSettle();
      expect(
        viewer.transformationController!.value.getMaxScaleOnAxis(),
        closeTo(1, .01),
      );
      await tester.tap(find.byKey(const ValueKey('floor-f2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('here-otherFloor')), findsOneWidget);
      expectNoFlutterError(tester);
    });

    testWidgets('missing table position shows the explanation', (tester) async {
      setViewport(tester, const Size(390, 844));
      final hub = newTestHub();
      await hub.start();
      final outcome = await hub.context.scan('AICOS-DEMO-PN-B09');
      hub.context.confirmScan(outcome as ScanNeedsConfirm);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: IndoorMapScreen(hub: hub),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('here-missingPosition')),
        findsOneWidget,
      );
      expect(find.textContaining('chưa có dữ liệu vị trí'), findsOneWidget);
    });

    testWidgets(
      'branch without a layout shows an empty state, error offers retry',
      (tester) async {
        setViewport(tester, const Size(390, 844));
        final hub = newTestHub(repository: _NoMapRepository());
        await hub.start();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: IndoorMapScreen(hub: hub),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Chưa có bản đồ'), findsOneWidget);

        final repo = newDemoRepository();
        final hub2 = newTestHub(repository: repo);
        await hub2.start();
        repo.scenario.update(offline: true);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: IndoorMapScreen(key: UniqueKey(), hub: hub2),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Đang ngoại tuyến'), findsOneWidget);
        repo.scenario.update(offline: false);
        await tester.tap(find.text('Thử lại'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('floor-f1')), findsOneWidget);
      },
    );

    for (final (name, size) in customerViewports) {
      for (final scale in customerTextScales) {
        testWidgets('map fits at $name text x$scale', (tester) async {
          setViewport(tester, size, scale: scale);
          final hub = newTestHub();
          await hub.start();
          await hub.context.scan('AICOS-DEMO-Q3-T05');
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: IndoorMapScreen(hub: hub),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('legend-wc')));
          await tester.pumpAndSettle();
          expectNoFlutterError(tester);
        });
      }
    }
  });
}
