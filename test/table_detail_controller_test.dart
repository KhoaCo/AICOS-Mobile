import 'package:aicos_mobile/controllers/table_detail_controller.dart';
import 'package:aicos_mobile/models/demo_credentials.dart';
import 'package:aicos_mobile/models/demo_table_repository.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/repositories/demo_order_change_repository.dart';
import 'package:aicos_mobile/repositories/demo_session_repository.dart';
import 'package:aicos_mobile/repositories/demo_table_operations_repository.dart';
import 'package:aicos_mobile/repositories/table_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    final cashier = DemoCredentials.authenticate(
      account: 'NV1024',
      password: DemoCredentials.password,
    )!;
    DemoSessionRepository.instance.start(cashier.toSession());
  });

  tearDown(() {
    DemoSessionRepository.instance.clear();
    DemoTableRepository.instance.resetDemoData();
    DemoOrderChangeRepository.instance.resetDemoData();
    DemoTableOperationsRepository.instance.resetDemoData();
  });

  test('coordinates permissions and pending order changes', () {
    final TableRepository tables = DemoTableRepository.instance;
    final controller = TableDetailController(tableCode: 'S02', tables: tables);
    addTearDown(controller.dispose);
    var notifications = 0;
    controller.addListener(() => notifications++);

    expect(controller.table?.status, TableStatus.occupied);
    expect(controller.canManagePayments, isTrue);
    expect(controller.canManageTableOperations, isTrue);
    expect(controller.pendingOrderChangeCount, 0);

    final order = controller.table!.orders.last;
    final result = controller.updateItem(
      order: order,
      itemIndex: 0,
      quantity: 1,
      note: 'Ít ngọt',
      reason: 'Khách yêu cầu giảm ngọt',
    );

    expect(result, OrderChangeResult.success);
    expect(controller.pendingOrderChangeCount, 1);
    expect(notifications, greaterThan(0));
  });

  test('ends a fully paid session and exposes the refreshed table', () {
    final controller = TableDetailController(tableCode: 'S05');
    addTearDown(controller.dispose);

    expect(controller.table?.unpaidAmount, 0);
    expect(controller.endSession(), isTrue);
    expect(controller.table?.status, TableStatus.cleaning);
  });
}
