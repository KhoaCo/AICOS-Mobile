import 'main_operations.dart';
import 'table_model.dart';
import 'takeaway_order.dart';

/// Presentation only: the real order ID/code remains the navigation identity.
class TakeawayMapEntry {
  const TakeawayMapEntry({
    required this.id,
    required this.code,
    required this.status,
    required this.amount,
    required this.time,
    this.ready = false,
    this.searchText = '',
  });

  factory TakeawayMapEntry.main(MainOrder order) => TakeawayMapEntry(
    id: order.id,
    code: order.code,
    status: order.fulfillmentMode == 'WholeOrder'
        ? order.statusLabel
        : 'Theo dõi từng ly',
    amount: order.amount,
    time:
        '${order.createdAt.hour.toString().padLeft(2, '0')}:${order.createdAt.minute.toString().padLeft(2, '0')}',
    ready: order.fulfillmentMode == 'WholeOrder' && order.status == 'Ready',
  );

  factory TakeawayMapEntry.demo(TakeawayOrder order) => TakeawayMapEntry(
    id: order.code,
    code: order.code,
    status: switch (order.barStatus) {
      BarOrderStatus.waiting => 'Chờ Bar',
      BarOrderStatus.preparing => 'Đang pha chế',
      BarOrderStatus.completed => 'Bar đã xong',
    },
    amount: order.totalAmount,
    time: order.orderedAt,
    ready: order.barStatus == BarOrderStatus.completed,
    searchText: '${order.customerName} ${order.pickupCode}',
  );

  final String id, code, status, time, searchText;
  final int amount;
  final bool ready;
}
