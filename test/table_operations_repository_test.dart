import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/models/table_operation.dart';
import 'package:aicos_mobile/repositories/demo_table_operations_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tables = DemoTableRepository.instance;
  final operations = DemoTableOperationsRepository.instance;

  tearDown(() {
    tables.resetDemoData();
    operations.resetDemoData();
  });

  test('move transfers the complete session and clears the source table', () {
    final source = tables.findByCode('S02')!;

    expect(
      operations.moveTable(sourceCode: 'S02', targetCode: 'S08'),
      TableOperationResult.success,
    );

    final moved = tables.findByCode('S08')!;
    final cleared = tables.findByCode('S02')!;
    expect(moved.status, TableStatus.occupied);
    expect(moved.guestCount, source.guestCount);
    expect(moved.orders.length, source.orders.length);
    expect(cleared.status, TableStatus.cleaning);
    expect(cleared.orders, isEmpty);
    expect(operations.historyFor('S08').single.type, TableOperationType.move);
  });

  test('move rejects a target that cannot fit the guest count', () {
    expect(
      operations.moveTable(sourceCode: 'S02', targetCode: 'S06'),
      TableOperationResult.insufficientSeats,
    );
    expect(tables.findByCode('S02')!.status, TableStatus.occupied);
  });

  test('merge combines orders and sends source table to cleaning', () {
    final sourceOrders = tables.findByCode('S09')!.orders.length;
    final targetOrders = tables.findByCode('B03')!.orders.length;

    expect(
      operations.mergeTables(sourceCode: 'S09', targetCode: 'B03'),
      TableOperationResult.success,
    );

    expect(tables.findByCode('S09')!.status, TableStatus.cleaning);
    expect(
      tables.findByCode('B03')!.orders.length,
      sourceOrders + targetOrders,
    );
    expect(tables.findByCode('B03')!.guestCount, 10);
  });

  test('split bill stores a draft without changing the current bill', () {
    final table = tables.findByCode('S07')!;
    final order = table.orders.single;
    final billBefore = order.bill;

    expect(
      operations.createSplitDraft(
        tableCode: table.code,
        lines: [
          SplitBillLine(
            orderCode: order.code,
            itemIndex: 0,
            itemName: order.items.single.name,
            quantity: 1,
            unitPrice: order.items.single.unitPrice,
          ),
        ],
      ),
      TableOperationResult.success,
    );

    expect(operations.splitDrafts.single.amount, 45000);
    expect(tables.findByCode('S07')!.orders.single.bill, same(billBefore));
    expect(
      operations.historyFor('S07').single.status,
      TableOperationStatus.draft,
    );
  });

  test('bill adjustment stays pending and does not mutate amount', () {
    final order = tables.findByCode('S02')!.orders[1];

    expect(
      operations.requestBillAdjustment(
        tableCode: 'S02',
        orderCode: order.code,
        amount: -5000,
        reason: 'Khuyến mãi tại quầy',
      ),
      TableOperationResult.success,
    );

    expect(tables.findByCode('S02')!.orders[1].amount, order.amount);
    expect(operations.adjustmentRequests.single.amount, -5000);
    expect(
      operations.historyFor('S02').single.status,
      TableOperationStatus.pendingApproval,
    );
  });
}
