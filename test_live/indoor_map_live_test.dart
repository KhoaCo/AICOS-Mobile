// Live check of R7 (the public map) against a real gateway. NOT part of `flutter test`: it only runs when it is given an address, and it
// must only ever be given an ISOLATED test stack.
//
//   flutter test test_live/indoor_map_live_test.dart ^
//     --dart-define=GE_BASE=http://127.0.0.1:18090 --dart-define=GE_TENANT=<tenant code> ^
//     --dart-define=GE_BRANCH=<branch id> --dart-define=GE_QR=<QR token of a table that is placed on the plan>
import 'package:aicos_mobile/controllers/customer/customer_context_controller.dart';
import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/indoor_map_controller.dart';
import 'package:aicos_mobile/models/customer/indoor_map_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const _base = String.fromEnvironment('GE_BASE');
const _tenant = String.fromEnvironment('GE_TENANT');
const _branch = String.fromEnvironment('GE_BRANCH');
const _qr = String.fromEnvironment('GE_QR');

void main() {
  final skip = (_base.isEmpty || _branch.isEmpty || _qr.isEmpty)
      ? 'give GE_BASE, GE_TENANT, GE_BRANCH and GE_QR (an isolated stack only)'
      : null;

  test(
    'real stack: the public floor plan becomes a map, and the scanned table is marked on it',
    skip: skip,
    () async {
      final hub = CustomerHub(
        repository: MainCustomerRepository(
          MainBackendClient(baseUrl: Uri.parse(_base), client: http.Client()),
          tenantCode: _tenant,
        ),
      );
      addTearDown(hub.dispose);
      await hub.start();

      final layout = await hub.repository.indoorLayout(_branch);
      expect(layout, isNotNull, reason: 'the branch has placed tables');
      // ignore: avoid_print
      print(
        'R7 live: floors ${[for (final f in layout!.floors) '${f.label} (${f.tables.length} bàn, ${f.aspectRatio.toStringAsFixed(2)})']}',
      );
      expect(layout.floors.length, greaterThanOrEqualTo(2));
      expect(layout.occupancyKnown, isFalse);
      for (final floor in layout.floors) {
        for (final table in floor.tables) {
          expect(table.x, inInclusiveRange(0, 1));
          expect(table.y, inInclusiveRange(0, 1));
        }
      }

      // The places the manager put on the map (toilets, cashier, entrance...) come with the plan.
      final types = {
        for (final floor in layout.floors)
          for (final facility in floor.facilities) facility.type,
      };
      // ignore: avoid_print
      print('R7 live: facilities ${types.map((t) => t.name).toList()..sort()}');
      expect(
        types,
        containsAll([
          FacilityType.wc,
          FacilityType.cashier,
          FacilityType.entrance,
        ]),
      );
      for (final floor in layout.floors) {
        for (final facility in floor.facilities) {
          expect(facility.x, inInclusiveRange(0, 1));
          expect(facility.y, inInclusiveRange(0, 1));
          expect(facility.x + facility.w, lessThanOrEqualTo(1 + 1e-9));
          expect(facility.y + facility.h, lessThanOrEqualTo(1 + 1e-9));
        }
      }

      // Scan a placed table: "you are here" must find it on its floor.
      expect(await hub.context.scan(_qr), isA<ScanAccepted>());
      final map = IndoorMapController(hub.repository, hub.context);
      await map.load();
      // ignore: avoid_print
      print(
        'R7 live: seated at ${hub.context.session!.tableCode} (${hub.context.session!.floorLabel}); map opens on "${map.floor?.label}"; marker ${map.youAreHere.kind.name}',
      );
      expect(map.youAreHere.kind, YouAreHereKind.found);
      expect(map.youAreHere.table!.code, hub.context.session!.tableCode);
      expect(map.floor!.label, hub.context.session!.floorLabel);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
