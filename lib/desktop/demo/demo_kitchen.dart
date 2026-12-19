import '../../models/main_cup_serving.dart';
import '../../models/main_operations.dart';
import '../kds_source.dart';

export '../kds_source.dart' show KdsConflict, KdsTicket;

/// In-memory kitchen of the Demo workspaces: the same ticket shape and the same stale checks as the Main API (expected status and cycle),
/// so a Demo run teaches the real behaviour. Orders created in the Cashier workspace arrive here as tickets.
class DemoKitchen {
  DemoKitchen({DateTime Function()? now}) : _now = now ?? DateTime.now {
    _seed();
  }

  final DateTime Function() _now;
  final List<JsonObject> _rows = [];
  var _next = 1;

  /// Tests set this to see the loading failure and retry states.
  int failLoads = 0;

  Future<List<KdsTicket>> fetch() async {
    if (failLoads > 0) {
      failLoads--;
      throw StateError('demo kitchen unavailable');
    }
    return [for (final row in _rows) KdsTicket(_copy(row))];
  }

  /// One ticket as it is now, without the load failure of [fetch] (selecting a ticket reads it again).
  KdsTicket? peek(String id) {
    final row = _rows
        .where((r) => jsonObject(r['ticket'])['id'] == id)
        .firstOrNull;
    return row == null ? null : KdsTicket(_copy(row));
  }

  void addOrder({
    required String orderCode,
    required String? tableCode,
    String? areaName,
    int minutesAgo = 0,
    required List<({String name, int quantity, String? note})> items,
  }) {
    _rows.add(
      _row(
        orderCode: orderCode,
        table: tableCode,
        area: areaName,
        minutesAgo: minutesAgo,
        items: items,
      ),
    );
  }

  /// Takes a waiting ticket. Refused (409) when somebody else took it first or it was remade since the screen was read.
  void accept(
    String id, {
    required String actorName,
    required String expectedStatus,
    required int expectedCycle,
  }) {
    final row = _find(id);
    final ticket = jsonObject(row['ticket']);
    if (ticket['status'] != expectedStatus ||
        (ticket['remakeCount'] as int? ?? 0) != expectedCycle ||
        row['acceptance'] != null ||
        row['cancellationPending'] == true ||
        row['recoveryHoldReason'] != null ||
        !{'Pending', 'Brewing'}.contains(ticket['status'])) {
      throw const KdsConflict();
    }
    ticket['status'] = 'Brewing';
    row['acceptance'] = {
      'acceptedName': actorName,
      'acceptedAtUtc': _now().toUtc().toIso8601String(),
    };
  }

  /// Finishes the whole ticket (WholeOrder mode). Only a ticket somebody accepted and that is still brewing can be finished.
  void markReady(
    String id, {
    required String expectedStatus,
    required int expectedCycle,
  }) {
    final row = _find(id);
    final ticket = jsonObject(row['ticket']);
    if (ticket['status'] != expectedStatus ||
        expectedStatus != 'Brewing' ||
        (ticket['remakeCount'] as int? ?? 0) != expectedCycle ||
        row['acceptance'] == null ||
        row['cancellationPending'] == true ||
        row['recoveryHoldReason'] != null) {
      throw const KdsConflict();
    }
    ticket['status'] = 'ReadyForPickup';
    jsonObject(row['acceptance'])['completedAtUtc'] = _now()
        .toUtc()
        .toIso8601String();
  }

  /// The Backend flags a ticket (cancellation under verification, recovery hold); tests use it to see the locked state.
  void flag(String id, {bool cancellationPending = false, String? hold}) {
    final row = _find(id);
    row['cancellationPending'] = cancellationPending;
    row['recoveryHoldReason'] = hold;
  }

  /// A second Barista took the ticket meanwhile (used by tests of the stale case).
  void takeBy(String id, String actorName) {
    final row = _find(id);
    jsonObject(row['ticket'])['status'] = 'Brewing';
    row['acceptance'] = {
      'acceptedName': actorName,
      'acceptedAtUtc': _now().toUtc().toIso8601String(),
    };
  }

  JsonObject _find(String id) {
    final row = _rows
        .where((r) => jsonObject(r['ticket'])['id'] == id)
        .firstOrNull;
    if (row == null) throw const KdsConflict();
    return row;
  }

  JsonObject _copy(JsonObject row) => {
    ...row,
    'ticket': {...jsonObject(row['ticket'])},
    'acceptance': row['acceptance'] == null
        ? null
        : {...jsonObject(row['acceptance'])},
  };

  void _seed() {
    _rows.addAll([
      _row(
        orderCode: 'BK-2041',
        table: 'S02',
        area: 'Tầng trệt',
        minutesAgo: 9,
        items: const [
          (name: 'Phin Sữa Đá Đậm Vị', quantity: 2, note: 'Ít đá'),
          (name: 'Bạc Xỉu Hạnh Nhân', quantity: 1, note: null),
        ],
      ),
      _row(
        orderCode: 'BK-2042',
        table: 'L03',
        area: 'Lầu 1',
        minutesAgo: 5,
        items: const [(name: 'Trà Đào Cam Sả', quantity: 1, note: 'Ít ngọt')],
      ),
      _row(
        orderCode: 'BK-2043',
        table: null,
        area: null,
        minutesAgo: 3,
        items: const [
          (name: 'Cà Phê Muối', quantity: 2, note: 'Mang về, lấy ngay'),
        ],
      ),
      _brewing(
        _row(
          orderCode: 'BK-2038',
          table: 'B01',
          area: 'Ban công',
          minutesAgo: 14,
          items: const [(name: 'Matcha Đá Xay', quantity: 1, note: null)],
        ),
        'Gia Bảo',
      ),
    ]);
  }

  JsonObject _brewing(JsonObject row, String by) {
    jsonObject(row['ticket'])['status'] = 'Brewing';
    row['acceptance'] = {
      'acceptedName': by,
      'acceptedAtUtc': _now()
          .toUtc()
          .subtract(const Duration(minutes: 8))
          .toIso8601String(),
    };
    return row;
  }

  JsonObject _row({
    required String orderCode,
    required String? table,
    required String? area,
    required int minutesAgo,
    required List<({String name, int quantity, String? note})> items,
  }) {
    final id = 'demo-ticket-${_next++}';
    final created = _now().toUtc().subtract(Duration(minutes: minutesAgo));
    return {
      'ticket': {
        'id': id,
        'orderId': 'demo-order-$id',
        'orderCode': orderCode,
        'status': 'Pending',
        'remakeCount': 0,
        'tableNumber': table,
        'createdAtUtc': created.toIso8601String(),
        'totalCups': items.fold<int>(0, (sum, i) => sum + i.quantity),
      },
      'acceptance': null,
      'fulfillmentMode': 'WholeOrder',
      'recoveryHoldReason': null,
      'cancellationPending': false,
      'areaName': area,
      'orderedAtUtc': created.toIso8601String(),
      'items': [
        for (final item in items)
          {
            'productName': item.name,
            'quantity': item.quantity,
            'note': item.note,
          },
      ],
    };
  }
}

/// The Demo kitchen as a [KdsSource]: whole-order tickets only, answers at once, and the same stale checks as the Main API.
class DemoKdsSource implements KdsSource {
  DemoKdsSource(this.kitchen);
  final DemoKitchen kitchen;

  @override
  Future<List<KdsTicket>> fetch() => kitchen.fetch();
  @override
  bool get hasMore => false;
  @override
  Future<List<KdsTicket>> fetchMore() async => const [];
  @override
  Future<KdsTicket> detail(String id) async =>
      kitchen.peek(id) ?? (throw const KdsConflict());
  @override
  Future<MainCupSnapshot?> cups(KdsTicket ticket) async => null;
  @override
  Future<void> accept(KdsTicket ticket, {required String actorName}) async =>
      kitchen.accept(
        ticket.id,
        actorName: actorName,
        expectedStatus: ticket.ticket.status,
        expectedCycle: ticket.ticket.cycle,
      );
  @override
  Future<void> markReady(KdsTicket ticket) async => kitchen.markReady(
    ticket.id,
    expectedStatus: ticket.ticket.status,
    expectedCycle: ticket.ticket.cycle,
  );
  @override
  Future<void> cupAction(MainCup cup, String action) async =>
      throw StateError('Demo has no per-cup tickets');
  @override
  bool get supportsPrinting => false;
  @override
  Future<JsonObject> preview(String jobId) async =>
      throw StateError('Demo has no print jobs');
  @override
  Future<void> requestLabels(
    KdsTicket ticket,
    List<JsonObject> selection,
  ) async => throw StateError('Demo has no print jobs');
  @override
  Future<void> reprintSlip(KdsTicket ticket, JsonObject job) async =>
      throw StateError('Demo has no print jobs');
  @override
  bool get hasUncertain => false;
  @override
  Future<void> retryUncertain() async {}
  @override
  void dispose() {}
}
