import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/home_dashboard_data.dart';
import 'package:aicos_mobile/models/qr_order_request.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/demo_staff_operations_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final operations = DemoStaffOperationsRepository.instance;
  final tables = DemoTableRepository.instance;

  tearDown(() {
    tables.resetDemoData();
    operations.resetDemoData();
  });

  test('keeps QR and support mutations outside Home screen state', () {
    expect(operations.pendingSupportCount, 3);
    expect(
      operations.qrOrders
          .where((order) => order.status == QrOrderStatus.pendingReview)
          .length,
      3,
    );

    expect(operations.acceptSupportRequest(0), isTrue);
    expect(operations.acceptQrOrder('#QR-092'), isTrue);

    expect(operations.pendingSupportCount, 2);
    expect(
      operations.supportRequests.first.status,
      SupportRequestStatus.accepted,
    );
    expect(operations.qrOrders.first.status, QrOrderStatus.accepted);
  });

  test('derives dashboard and order tracking from table repository', () {
    final occupiedBefore = operations.occupiedTableCount;
    const order = TableOrderRound(
      code: '#BK-SHARED',
      itemCount: 1,
      barStatus: BarOrderStatus.waiting,
      amount: 39000,
      orderedAt: '17:30',
      items: [
        OrderItem(
          name: 'Phin Sữa Đá',
          quantity: 1,
          unitPrice: 39000,
          options: 'Size M',
          status: OrderItemStatus.waiting,
        ),
      ],
    );

    expect(
      tables.saveSubmittedOrder(tableCode: 'S01', guestCount: 2, order: order),
      isTrue,
    );

    expect(operations.occupiedTableCount, occupiedBefore + 1);
    expect(
      operations.barOrders.any((item) => item.orderCode == '#BK-SHARED'),
      isTrue,
    );
    expect(
      operations.orderItems.any((item) => item.orderCode == '#BK-SHARED'),
      isTrue,
    );
    expect(
      operations.pendingPaymentTables.any((table) => table.code == 'S01'),
      isTrue,
    );
  });
}
