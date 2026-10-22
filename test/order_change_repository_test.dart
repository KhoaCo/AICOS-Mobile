import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/order_change_request.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/demo_order_change_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tables = DemoTableRepository.instance;
  final changes = DemoOrderChangeRepository.instance;

  tearDown(() {
    tables.resetDemoData();
    changes.resetDemoData();
  });

  void saveDraftOrder() {
    tables.saveSubmittedOrder(
      tableCode: 'S01',
      guestCount: 2,
      order: const TableOrderRound(
        code: '#DRAFT-01',
        itemCount: 2,
        barStatus: BarOrderStatus.waiting,
        amount: 30000,
        orderedAt: '10:00',
        sentToBar: false,
        items: [
          OrderItem(
            name: 'Cà phê',
            quantity: 1,
            unitPrice: 10000,
            options: 'Size M',
            status: OrderItemStatus.waiting,
          ),
          OrderItem(
            name: 'Trà',
            quantity: 1,
            unitPrice: 20000,
            options: 'Size M',
            status: OrderItemStatus.waiting,
          ),
        ],
      ),
    );
  }

  test('unsent order can be edited directly and totals are recalculated', () {
    saveDraftOrder();

    expect(
      changes.updateItem(
        tableCode: 'S01',
        orderCode: '#DRAFT-01',
        itemIndex: 0,
        quantity: 2,
        note: 'Ít ngọt',
        reason: '',
      ),
      OrderChangeResult.success,
    );

    final order = tables.findByCode('S01')!.orders.single;
    expect(order.itemCount, 3);
    expect(order.amount, 40000);
    expect(order.items.first.note, 'Ít ngọt');
    expect(
      changes.historyFor(order.code).single.status,
      OrderChangeRequestStatus.completed,
    );
  });

  test('direct item cancellation keeps audit record and updates amount', () {
    saveDraftOrder();

    expect(
      changes.cancelItem(
        tableCode: 'S01',
        orderCode: '#DRAFT-01',
        itemIndex: 0,
        reason: 'Khách đổi món',
      ),
      OrderChangeResult.success,
    );

    final order = tables.findByCode('S01')!.orders.single;
    expect(order.items.first.status, OrderItemStatus.cancelled);
    expect(order.itemCount, 1);
    expect(order.amount, 20000);
  });

  test('sent order creates pending request without mutating the item', () {
    final order = tables.findByCode('S02')!.orders[1];
    final quantityBefore = order.items.single.quantity;

    expect(
      changes.updateItem(
        tableCode: 'S02',
        orderCode: order.code,
        itemIndex: 0,
        quantity: 2,
        note: 'Giảm ngọt',
        reason: 'Khách đổi yêu cầu',
      ),
      OrderChangeResult.success,
    );

    expect(
      tables.findByCode('S02')!.orders[1].items.single.quantity,
      quantityBefore,
    );
    expect(
      changes.historyFor(order.code).single.status,
      OrderChangeRequestStatus.pendingApproval,
    );
    expect(changes.pendingCountForTable('S02'), 1);
  });

  test('duplicate pending request is rejected', () {
    final order = tables.findByCode('S03')!.orders.single;
    OrderChangeResult send() => changes.cancelItem(
      tableCode: 'S03',
      orderCode: order.code,
      itemIndex: 0,
      reason: 'Khách không dùng món',
    );

    expect(send(), OrderChangeResult.success);
    expect(send(), OrderChangeResult.duplicate);
    expect(
      changes.historyFor(order.code).single.status,
      OrderChangeRequestStatus.pendingBar,
    );
  });

  test('paid order remains locked', () {
    final order = tables.findByCode('S02')!.orders.first;

    expect(
      changes.cancelOrder(
        tableCode: 'S02',
        orderCode: order.code,
        reason: 'Khách yêu cầu hủy',
      ),
      OrderChangeResult.locked,
    );
    expect(changes.historyFor(order.code), isEmpty);
  });

  test('direct order cancellation keeps record but zeroes active total', () {
    saveDraftOrder();

    expect(
      changes.cancelOrder(
        tableCode: 'S01',
        orderCode: '#DRAFT-01',
        reason: 'Khách hủy toàn bộ',
      ),
      OrderChangeResult.success,
    );

    final order = tables.findByCode('S01')!.orders.single;
    expect(order.isCancelled, isTrue);
    expect(order.amount, 0);
    expect(
      order.items.every((item) => item.status == OrderItemStatus.cancelled),
      isTrue,
    );
  });
}
