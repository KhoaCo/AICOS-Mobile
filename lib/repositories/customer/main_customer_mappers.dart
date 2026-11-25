import '../../models/customer/customer_models.dart';
import '../../models/main_operations.dart';

/// Pure mapping of the guest (table QR) Backend responses to the app models. A shape the app does not understand throws
/// [FormatException] / [TypeError]; the repository turns that into one honest "malformed data" message.
abstract final class MainCustomerMappers {
  /// `GET/PUT /api/v1/orders/qr/cart…` → [SharedCart]. Money is whole VND; a fraction is refused, never rounded.
  static SharedCart cart(Object? json) {
    final map = jsonObject(json);
    final sessionId = map['sessionId'] as String;
    final version = map['version'] as String? ?? '';
    final lines = <SharedCartLine>[
      for (final raw in jsonObjects(map['lines']))
        () {
          final options = raw['options'] == null
              ? const <JsonObject>[]
              : jsonObjects(raw['options']);
          return SharedCartLine(
            lineId: raw['lineId'] as String,
            productId: raw['productId'] as String,
            productName: (raw['productName'] as String).trim(),
            quantity: raw['quantity'] as int,
            unitPrice: money(raw['unitPrice']),
            totalPrice: money(raw['totalPrice']),
            note: ((raw['note'] as String?) ?? '').trim(),
            optionIds: [for (final o in options) o['optionId'] as String],
            optionLabels: [for (final o in options) o['name'] as String],
            problem: raw['problem'] as String?,
          );
        }(),
    ];
    return SharedCart(
      sessionId: sessionId,
      lines: lines,
      version: version,
      total: money(map['total']),
      hasProblems: map['hasProblems'] == true,
    );
  }

  /// Backend order status → what the guest sees. Forward-only ranking is done by the order controller.
  static GuestOrderStatus status(String? status, {DateTime? deliveredAt}) {
    final mapped = switch (status) {
      'Cancelled' || 'NoShow' || 'Unfulfillable' => GuestOrderStatus.cancelled,
      'Completed' => GuestOrderStatus.served,
      'Ready' => GuestOrderStatus.ready,
      'Preparing' => GuestOrderStatus.preparing,
      _ => GuestOrderStatus.received,
    };
    if (mapped != GuestOrderStatus.cancelled && deliveredAt != null) {
      return GuestOrderStatus.served;
    }
    return mapped;
  }

  static DateTime? _time(Object? value) =>
      value is String ? DateTime.parse(value).toLocal() : null;

  /// An order of the session: `OrderResponse` (checkout, by-key) or one entry of `QrBillResponse.orders`.
  /// [round] is the position of the order among the orders of the table (1, 2, …); the checkout answer does not carry it.
  static GuestOrder order(
    Object? json, {
    required String sessionId,
    int round = 1,
    String operationKey = '',
  }) {
    final map = jsonObject(json);
    final id = (map['id'] ?? map['orderId']) as String;
    final created = _time(map['createdAtUtc'] ?? map['createdAt'])!;
    final deliveredAt = _time(map['deliveredAtUtc']);
    final readyAt = _time(map['readyAtUtc']);
    final status = MainCustomerMappers.status(
      map['status'] as String?,
      deliveredAt: deliveredAt,
    );
    return GuestOrder(
      id: id,
      code: map['orderCode'] as String,
      sessionId: sessionId,
      round: round,
      operationKey: operationKey,
      createdAt: created,
      status: status,
      note: ((map['note'] as String?) ?? '').trim(),
      statusTimes: {
        GuestOrderStatus.received: created,
        GuestOrderStatus.ready: ?readyAt,
        GuestOrderStatus.served: ?deliveredAt,
      },
      lines: [
        for (final item in jsonObjects(map['items']))
          GuestOrderLine(
            productId: item['productId'] as String,
            name: (item['productName'] as String).trim(),
            optionLabels: item['options'] == null
                ? const []
                : [
                    for (final o in jsonObjects(item['options']))
                      o['name'] as String,
                  ],
            note: ((item['note'] as String?) ?? '').trim(),
            quantity: item['quantity'] as int,
            unitPrice: money(item['unitPrice']),
          ),
      ],
    );
  }

  /// `GET /api/v1/orders/qr/session/bill` → the bill the guest watches. The guest never pays in the app: [SessionBill.attempt] stays null.
  static SessionBill bill(Object? json) {
    final map = jsonObject(json);
    final sessionId = map['sessionId'] as String;
    final raw = jsonObjects(map['orders'])
      ..sort(
        (a, b) => DateTime.parse(
          a['createdAtUtc'] as String,
        ).compareTo(DateTime.parse(b['createdAtUtc'] as String)),
      );
    final orders = [
      for (var i = 0; i < raw.length; i++)
        order(raw[i], sessionId: sessionId, round: i + 1),
    ];
    final total = money(map['total']);
    final due = money(map['due']);
    return SessionBill(
      sessionId: sessionId,
      orders: orders,
      paid: total > 0 && due <= 0,
    );
  }

  /// The session state the guest needs from the same bill answer.
  static TableSession session(TableSession known, Object? json) {
    final map = jsonObject(json);
    final closed = map['status'] == 'Closed';
    final total = money(map['total']);
    final due = money(map['due']);
    return known.copyWith(
      status: closed
          ? TableSessionStatus.closed
          : (total > 0 && due <= 0)
          ? TableSessionStatus.paid
          : TableSessionStatus.open,
      checkoutLocked: map['checkoutLocked'] == true,
    );
  }
}
