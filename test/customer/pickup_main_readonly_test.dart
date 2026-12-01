import 'dart:convert';

import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/controllers/customer/pickup_controller.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/models/customer/pickup_models.dart';
import 'package:aicos_mobile/repositories/customer/main_customer_repository.dart';
import 'package:aicos_mobile/repositories/customer/main_pickup_repository.dart';
import 'package:aicos_mobile/repositories/customer/pickup_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_customer_fixtures.dart';
import 'table_ordering_fixtures.dart';

// The pre-order against a fake of the real Backend contract, read only (slots and "my orders"). Creating and paying stay off.
// Nothing here is evidence about the real server; the contract was read from the Backend source (docs/CUSTOMER_PICKUP_API_MAPPING.md).

const _email = 'khach@aicos.test';
const _password = 'Matkhau-123';
const _branch = 'b0000000-0000-4000-8000-000000000001';

Map<String, dynamic> _order({
  String id = 'o-1',
  String code = 'PT-0001',
  String type = 'Takeaway',
  String status = 'Pending',
  String payment = 'Unpaid',
  String? slot = '2026-11-25T03:15:00Z',
  String? due = '2026-11-25T03:10:00Z',
  String refund = 'None',
  String? reason,
  List<Map<String, dynamic>>? items,
}) => {
  'id': id,
  'orderCode': code,
  'branchId': _branch,
  'type': type,
  'status': status,
  'paymentStatus': payment,
  'finalAmount': 70000,
  'createdAtUtc': '2026-11-25T03:00:00Z',
  'pickupSlotStartUtc': slot,
  'paymentDueAtUtc': due,
  'refundStatus': refund,
  'cancelledReason': reason,
  'note': 'gọi tên Lan',
  'items':
      items ??
      [
        {
          'productId': latteId,
          'productName': 'Latte',
          'unitPrice': 35000,
          'quantity': 2,
          'totalPrice': 70000,
          'note': null,
          'options': [
            {'name': 'Size L'},
          ],
        },
      ],
};

class _Rig {
  _Rig() {
    backend = FakeTableBackend();
    client = MockClient(_handle);
    repository = MainCustomerRepository(
      MainBackendClient(
        baseUrl: Uri.parse('http://gateway.test'),
        client: client,
      ),
      tenantCode: 'aicos-cashier-local',
    );
    hub = CustomerHub(repository: repository, newKey: () => 'op-${++_seq}');
    addTearDown(hub.dispose);
  }
  late final FakeTableBackend backend;
  late final MockClient client;
  late final MainCustomerRepository repository;
  late final CustomerHub hub;
  var _seq = 0;

  final requests = <http.Request>[];
  final orders = <Map<String, dynamic>>[];
  var slotsStatus = 200;
  var slotsBody = <String, dynamic>{
    'branch': {'id': _branch},
    'day': '2026-11-25',
    'slotMinutes': 15,
    'capacityPerSlot': 3,
    'cutoffMinutes': 10,
    'slots': [
      {
        'startUtc': '2026-11-25T03:00:00Z',
        'endUtc': '2026-11-25T03:15:00Z',
        'capacity': 3,
        'booked': 1,
        'remaining': 2,
        'locked': true,
        'available': false,
      },
      {
        'startUtc': '2026-11-25T03:15:00Z',
        'endUtc': '2026-11-25T03:30:00Z',
        'capacity': 3,
        'booked': 3,
        'remaining': 0,
        'locked': false,
        'available': false,
      },
      {
        'startUtc': '2026-11-25T03:30:00Z',
        'endUtc': '2026-11-25T03:45:00Z',
        'capacity': 3,
        'booked': 0,
        'remaining': 3,
        'locked': false,
        'available': true,
      },
    ],
  };

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path;
    if (path == '/api/v1/orders/pickup-slots/available' ||
        path == '/api/v1/orders/mine' ||
        path.startsWith('/api/v1/orders/o-') ||
        path == '/api/v1/orders/pickup' ||
        path.startsWith('/api/v1/payments')) {
      requests.add(request);
      if (path == '/api/v1/orders/pickup-slots/available') {
        return jsonOk(slotsBody, slotsStatus);
      }
      if (path == '/api/v1/orders/mine') return jsonOk(orders);
      final id = path.split('/').last;
      final found = orders.where((o) => o['id'] == id);
      return found.isEmpty
          ? jsonOk({'errorCode': 'not_found'}, 404)
          : jsonOk(found.first);
    }
    // Everything else (identity, branches, menu) is the shared fake.
    final copy = http.Request(request.method, request.url)
      ..headers.addAll(request.headers)
      ..body = request.body;
    return http.Response.fromStream(await backend.client.send(copy));
  }

  Future<void> signIn() async {
    await hub.start();
    await hub.context.login(_email, _password);
    await pumpEventQueue();
  }

  Iterable<http.Request> to(String part) =>
      requests.where((r) => r.url.path.contains(part));

  Iterable<http.Request> exactly(String path) =>
      requests.where((r) => r.url.path == path);
}

void main() {
  group('stage mapping (docs/CUSTOMER_PICKUP_API_MAPPING.md, section 2)', () {
    PickupStage stage(
      String status, {
      PickupPayment payment = PickupPayment.unpaid,
      String? refund,
      String? reason,
      DateTime? due,
      DateTime? now,
    }) => MainPickupMappers.stageOf(
      status: status,
      payment: payment,
      refundStatus: refund,
      cancelledReason: reason,
      dueAt: due,
      now: now ?? DateTime(2026, 11, 25, 10, 0),
    );

    test(
      'unpaid and inside the hold is awaiting payment; past the hold it is expired',
      () {
        final due = DateTime(2026, 11, 25, 10, 10);
        expect(stage('Pending', due: due), PickupStage.awaitingPayment);
        expect(stage('Pending', due: due, now: due), PickupStage.expired);
        expect(
          stage('Pending', due: due, now: due.add(const Duration(minutes: 1))),
          PickupStage.expired,
        );
      },
    );

    test('paid orders follow the kitchen', () {
      expect(
        stage('Pending', payment: PickupPayment.paid),
        PickupStage.confirmed,
      );
      expect(
        stage('Confirmed', payment: PickupPayment.paid),
        PickupStage.confirmed,
      );
      expect(
        stage('Preparing', payment: PickupPayment.paid),
        PickupStage.preparing,
      );
      expect(stage('Ready', payment: PickupPayment.paid), PickupStage.ready);
      expect(
        stage('Completed', payment: PickupPayment.paid),
        PickupStage.collected,
      );
    });

    test('closed without hand-over', () {
      expect(stage('NoShow', payment: PickupPayment.paid), PickupStage.noShow);
      expect(
        stage('Unfulfillable', payment: PickupPayment.paid),
        PickupStage.unfulfillable,
      );
      expect(stage('Cancelled'), PickupStage.cancelled);
      expect(
        stage('Cancelled', reason: 'Not paid in time.'),
        PickupStage.expired,
      );
      expect(
        stage(
          'Cancelled',
          payment: PickupPayment.paid,
          refund: 'RefundPending',
        ),
        PickupStage.refundPending,
      );
    });

    test('an unknown status is "unknown", never a guess', () {
      expect(stage('Teleported'), PickupStage.unknown);
      expect(PickupStage.unknown.label, 'Đang cập nhật');
    });

    test('Ready is not collected: only Completed is', () {
      expect(PickupStage.ready.label, isNot(PickupStage.collected.label));
      expect(
        stage('Ready', payment: PickupPayment.paid),
        isNot(PickupStage.collected),
      );
    });
  });

  group('orders mapping', () {
    PickupOrder? map(Map<String, dynamic> raw) => MainPickupMappers.order(
      raw,
      branchName: (_) => 'Chi nhánh 1',
      now: DateTime.utc(2026, 11, 25, 3, 0).toLocal(),
    );

    test('a pickup order carries its slot, lines, options and note', () {
      final order = map(_order())!;
      expect(order.code, 'PT-0001');
      expect(order.slotStart, DateTime.utc(2026, 11, 25, 3, 15).toLocal());
      expect(order.total, 70000);
      expect(order.lines.single.name, 'Latte');
      expect(order.lines.single.optionLabels, ['Size L']);
      expect(order.branchName, 'Chi nhánh 1');
      expect(order.note, 'gọi tên Lan');
      expect(order.stage, PickupStage.awaitingPayment);
    });

    test(
      'dine-in orders and takeaway orders without a slot are not pickup orders',
      () {
        expect(map(_order(type: 'DineIn')), isNull);
        expect(map(_order(slot: null)), isNull);
      },
    );
  });

  group('repository (read only)', () {
    test(
      'without a sign-in nothing is requested and the app is told to sign in',
      () async {
        final rig = _Rig();
        await rig.hub.start();
        final pickup = rig.hub.pickup!;
        expect(pickup, isNotNull);
        await pickup.chooseBranch(pickup.branches.first);
        await pickup.loadSlots();
        expect(pickup.slotsStatus.name, 'error');
        expect(
          rig.to('pickup-slots'),
          isEmpty,
          reason: 'no token, so no request',
        );
        await pickup.refreshOrders();
        expect(rig.to('/orders/mine'), isEmpty);
      },
    );

    test(
      'slots are read with the member token, the branch and the day',
      () async {
        final rig = _Rig();
        await rig.signIn();
        final pickup = rig.hub.pickup!;
        await pickup.chooseBranch(pickup.branches.first);
        await pickup.selectDay(DateTime(2026, 11, 25));
        final request = rig.to('pickup-slots').single;
        expect(request.method, 'GET');
        expect(request.url.queryParameters['date'], '2026-11-25');
        expect(request.url.queryParameters['branchId'], pickup.branch!.id);
        expect(request.headers['Authorization'], startsWith('Bearer '));
        expect(request.headers.containsKey('X-Table-Session'), isFalse);
        final slots = pickup.slots!;
        expect(slots.slots, hasLength(3));
        expect(slots.cutoffMinutes, 10);
        expect(slots.slots[0].locked, isTrue);
        expect(slots.slots[1].full, isTrue);
        expect(
          slots.slots[1].available,
          isFalse,
          reason: 'the server decides, not the app',
        );
        expect(
          slots.earliest!.start,
          DateTime.utc(2026, 11, 25, 3, 30).toLocal(),
        );
      },
    );

    test(
      'an error from the server shows a message and no slot is invented',
      () async {
        final rig = _Rig();
        await rig.signIn();
        rig.slotsStatus = 503;
        rig.slotsBody = {'errorCode': 'service.unavailable'};
        final pickup = rig.hub.pickup!;
        await pickup.chooseBranch(pickup.branches.first);
        await pickup.loadSlots();
        expect(pickup.slotsStatus.name, 'error');
        expect(pickup.slots, isNull);
      },
    );

    test(
      'my orders keep only pickup orders, newest first, with the branch name',
      () async {
        final rig = _Rig();
        rig.orders
          ..add(
            _order(
              id: 'o-1',
              code: 'PT-0001',
              due: DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 10))
                  .toIso8601String(),
            ),
          )
          ..add(_order(id: 'o-2', code: 'BAN-1', type: 'DineIn', slot: null))
          ..add(
            _order(
              id: 'o-3',
              code: 'PT-0003',
              status: 'Ready',
              payment: 'Paid',
              due: null,
            ),
          );
        await rig.signIn();
        final pickup = rig.hub.pickup!;
        await pickup.refreshOrders();
        expect(pickup.orders.map((o) => o.code), ['PT-0001', 'PT-0003']);
        expect(pickup.orders.last.stage, PickupStage.ready);
        expect(pickup.orders.last.payment, PickupPayment.paid);
        expect(pickup.activeOrders, hasLength(2));
        expect(
          rig.to('/orders/mine').first.headers['Authorization'],
          startsWith('Bearer '),
        );
      },
    );

    test("another customer's order is a plain not-found, never data", () async {
      final rig = _Rig();
      await rig.signIn();
      await expectLater(
        rig.hub.pickup!.refreshOrder('o-not-mine').then((o) => o),
        completion(isNull),
      );
      expect(rig.hub.pickup!.ordersError, isNotNull);
    });

    test(
      'creating, paying and cancelling are off: they fail honestly and send nothing',
      () async {
        final rig = _Rig();
        await rig.signIn();
        final repo = MainPickupRepository(rig.repository);
        expect(repo.capabilities.create, isFalse);
        final submission = PickupSubmission(
          branchId: _branch,
          slotStart: DateTime(2026, 11, 25, 10, 30),
          operationKey: 'k',
          lines: [
            PickupLine(
              productId: latteId,
              name: 'Latte',
              quantity: 1,
              unitPrice: 35000,
            ),
          ],
        );
        for (final call in [
          () => repo.createOrder(submission),
          () => repo.startPayment('o-1'),
          () => repo.cancel('o-1'),
        ]) {
          await expectLater(
            call(),
            throwsA(
              isA<CustomerApiException>().having(
                (e) => e.code,
                'code',
                'pickup.not_enabled',
              ),
            ),
          );
        }
        expect(rig.exactly('/api/v1/orders/pickup'), isEmpty);
        expect(rig.to('/payments'), isEmpty);
      },
    );

    test(
      'the controller refuses to submit and says why, without a request',
      () async {
        final rig = _Rig();
        await rig.signIn();
        final pickup = rig.hub.pickup!;
        await pickup.chooseBranch(pickup.branches.first);
        await pickup.loadSlots();
        expect(await pickup.submit(), PickupSubmitResult.invalid);
        expect(pickup.submitError, contains('chưa mở'));
        expect(rig.exactly('/api/v1/orders/pickup'), isEmpty);
      },
    );

    test('the repository never uses a Staff or Cashier route', () async {
      final rig = _Rig();
      rig.orders.add(_order());
      await rig.signIn();
      final pickup = rig.hub.pickup!;
      await pickup.chooseBranch(pickup.branches.first);
      await pickup.loadSlots();
      await pickup.refreshOrders();
      await pickup.refreshOrder('o-1');
      for (final r in rig.requests) {
        expect(r.url.path, isNot(contains('/deliver')));
        expect(r.url.path, isNot(contains('/no-show')));
        expect(r.url.path, isNot(contains('by-code')));
        expect(r.url.path, isNot(contains('/staff')));
        expect(r.method, 'GET');
      }
      expect(
        jsonEncode(rig.requests.map((r) => r.url.toString()).toList()),
        isNot(contains(_password)),
      );
    });
  });
}
