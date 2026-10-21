import 'package:flutter/foundation.dart';

import '../models/serving_task.dart';
import '../models/demo_table_repository.dart';
import '../models/table_model.dart';

class DemoServingRepository extends ChangeNotifier {
  DemoServingRepository._() {
    _restoreDemoHistory();
    _tables.addListener(notifyListeners);
  }

  static final instance = DemoServingRepository._();

  final DemoTableRepository _tables = DemoTableRepository.instance;
  final Map<String, String> _assignees = {};
  final Map<String, String> _claimedAt = {};
  final Map<String, String> _servedAt = {};

  List<ServingTask> get tasks {
    final result = <ServingTask>[];
    for (final table in _tables.tables) {
      for (final order in table.orders) {
        for (var index = 0; index < order.items.length; index++) {
          final item = order.items[index];
          if (item.status != OrderItemStatus.ready &&
              item.status != OrderItemStatus.serving &&
              item.status != OrderItemStatus.served) {
            continue;
          }
          final task = ServingTask(
            tableCode: table.code,
            orderCode: order.code,
            itemIndex: index,
            item: item,
            orderedBy: order.orderedBy ?? table.servedBy,
            orderedAt: order.orderedAt,
            sentToBarAt: order.sentToBarAt,
            barCompletedAt: order.barCompletedAt,
            barStatus: order.barStatus,
            billCode: order.bill?.code,
            billPrintStatus: order.bill?.printStatus,
            paymentStatus: order.bill?.paymentStatus,
          );
          result.add(
            ServingTask(
              tableCode: task.tableCode,
              orderCode: task.orderCode,
              itemIndex: task.itemIndex,
              item: task.item,
              assignee: _assignees[task.id],
              orderedBy: task.orderedBy,
              orderedAt: task.orderedAt,
              sentToBarAt: task.sentToBarAt,
              barCompletedAt: task.barCompletedAt,
              claimedAt: _claimedAt[task.id],
              servedAt: _servedAt[task.id],
              barStatus: task.barStatus,
              billCode: task.billCode,
              billPrintStatus: task.billPrintStatus,
              paymentStatus: task.paymentStatus,
            ),
          );
        }
      }
    }
    return result;
  }

  ServingActionResult claim(ServingTask task, String staffName) {
    if (_assignees.containsKey(task.id)) {
      return ServingActionResult.alreadyClaimed;
    }
    _assignees[task.id] = staffName;
    _claimedAt[task.id] = _timeLabel(DateTime.now());
    final updated = _changeStatus(
      task,
      OrderItemStatus.ready,
      OrderItemStatus.serving,
    );
    if (!updated) {
      _assignees.remove(task.id);
      _claimedAt.remove(task.id);
      return ServingActionResult.invalidState;
    }
    return ServingActionResult.success;
  }

  ServingActionResult release(ServingTask task, String staffName) {
    if (_assignees[task.id] != staffName) {
      return ServingActionResult.alreadyClaimed;
    }
    final updated = _changeStatus(
      task,
      OrderItemStatus.serving,
      OrderItemStatus.ready,
    );
    if (!updated) return ServingActionResult.invalidState;
    _assignees.remove(task.id);
    _claimedAt.remove(task.id);
    notifyListeners();
    return ServingActionResult.success;
  }

  ServingActionResult markServed(ServingTask task, String staffName) {
    if (_assignees[task.id] != staffName) {
      return ServingActionResult.alreadyClaimed;
    }
    final updated = _changeStatus(
      task,
      OrderItemStatus.serving,
      OrderItemStatus.served,
    );
    if (!updated) return ServingActionResult.invalidState;
    _servedAt[task.id] = _timeLabel(DateTime.now());
    return ServingActionResult.success;
  }

  void resetClaims() {
    _assignees.clear();
    _claimedAt.clear();
    _servedAt.clear();
    notifyListeners();
  }

  void resetDemoData() {
    _assignees.clear();
    _claimedAt.clear();
    _servedAt.clear();
    _tables.resetDemoData();
    _restoreDemoHistory();
  }

  bool _changeStatus(
    ServingTask task,
    OrderItemStatus expected,
    OrderItemStatus next,
  ) => _tables.updateOrderItemStatus(
    tableCode: task.tableCode,
    orderCode: task.orderCode,
    itemIndex: task.itemIndex,
    expectedStatus: expected,
    nextStatus: next,
  );

  void _restoreDemoHistory() {
    _assignees.addAll({
      'S02|#BK-881|0': 'Thùy Linh',
      'S02|#BK-881|1': 'Thùy Linh',
    });
    _claimedAt.addAll({'S02|#BK-881|0': '14:25', 'S02|#BK-881|1': '14:25'});
    _servedAt.addAll({'S02|#BK-881|0': '14:27', 'S02|#BK-881|1': '14:28'});
  }

  static String _timeLabel(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
