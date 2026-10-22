import 'package:flutter/foundation.dart';

import '../models/demo_table_repository.dart';
import '../models/order_change_request.dart';
import '../models/table_model.dart';
import 'demo_session_repository.dart';

enum OrderChangeResult { success, invalidState, locked, duplicate }

class DemoOrderChangeRepository extends ChangeNotifier {
  DemoOrderChangeRepository._();

  static final instance = DemoOrderChangeRepository._();

  final _tables = DemoTableRepository.instance;
  final _session = DemoSessionRepository.instance;
  final List<OrderChangeRequest> _requests = [];
  var _sequence = 0;

  List<OrderChangeRequest> historyFor(String orderCode) => List.unmodifiable(
    _requests.where((request) => request.orderCode == orderCode),
  );

  int pendingCountForTable(String tableCode) => _requests
      .where(
        (request) =>
            request.tableCode == tableCode &&
            request.status != OrderChangeRequestStatus.completed,
      )
      .length;

  OrderChangeResult updateItem({
    required String tableCode,
    required String orderCode,
    required int itemIndex,
    required int quantity,
    required String note,
    required String reason,
  }) {
    final current = _currentOrder(tableCode, orderCode);
    if (current == null || !_validItem(current, itemIndex)) {
      return OrderChangeResult.invalidState;
    }
    final mode = current.itemChangeMode;
    if (mode == OrderChangeMode.locked) return OrderChangeResult.locked;
    if (quantity < 1 || quantity > 20) return OrderChangeResult.invalidState;
    if (mode != OrderChangeMode.direct) {
      return _createRequest(
        tableCode: tableCode,
        order: current,
        type: OrderChangeType.modifyItem,
        mode: mode,
        reason: reason,
        itemIndex: itemIndex,
        requestedQuantity: quantity,
        requestedNote: note,
      );
    }

    final items = List<OrderItem>.of(current.items);
    final item = items[itemIndex];
    items[itemIndex] = item.copyWith(
      quantity: quantity,
      note: note.trim(),
      clearNote: note.trim().isEmpty,
    );
    final updated = _withRecalculatedTotals(current, items);
    if (!_tables.replaceOrder(
      tableCode: tableCode,
      orderCode: orderCode,
      updatedOrder: updated,
    )) {
      return OrderChangeResult.invalidState;
    }
    _record(
      tableCode: tableCode,
      order: current,
      type: OrderChangeType.modifyItem,
      status: OrderChangeRequestStatus.completed,
      reason: reason.trim().isEmpty
          ? 'Sửa trực tiếp trước khi gửi Bar'
          : reason,
      itemIndex: itemIndex,
      requestedQuantity: quantity,
      requestedNote: note,
    );
    return OrderChangeResult.success;
  }

  OrderChangeResult cancelItem({
    required String tableCode,
    required String orderCode,
    required int itemIndex,
    required String reason,
  }) {
    final current = _currentOrder(tableCode, orderCode);
    if (current == null || !_validItem(current, itemIndex)) {
      return OrderChangeResult.invalidState;
    }
    final mode = current.itemChangeMode;
    if (mode == OrderChangeMode.locked) return OrderChangeResult.locked;
    if (mode != OrderChangeMode.direct) {
      return _createRequest(
        tableCode: tableCode,
        order: current,
        type: OrderChangeType.cancelItem,
        mode: mode,
        reason: reason,
        itemIndex: itemIndex,
      );
    }

    final items = List<OrderItem>.of(current.items);
    items[itemIndex] = items[itemIndex].copyWith(
      status: OrderItemStatus.cancelled,
    );
    final updated = _withRecalculatedTotals(current, items);
    if (!_tables.replaceOrder(
      tableCode: tableCode,
      orderCode: orderCode,
      updatedOrder: updated,
    )) {
      return OrderChangeResult.invalidState;
    }
    _record(
      tableCode: tableCode,
      order: current,
      type: OrderChangeType.cancelItem,
      status: OrderChangeRequestStatus.completed,
      reason: reason,
      itemIndex: itemIndex,
    );
    return OrderChangeResult.success;
  }

  OrderChangeResult cancelOrder({
    required String tableCode,
    required String orderCode,
    required String reason,
  }) {
    final current = _currentOrder(tableCode, orderCode);
    if (current == null) return OrderChangeResult.invalidState;
    final mode = current.cancelOrderMode;
    if (mode == OrderChangeMode.locked) return OrderChangeResult.locked;
    if (mode != OrderChangeMode.direct) {
      return _createRequest(
        tableCode: tableCode,
        order: current,
        type: OrderChangeType.cancelOrder,
        mode: mode,
        reason: reason,
      );
    }

    final items = [
      for (final item in current.items)
        item.copyWith(status: OrderItemStatus.cancelled),
    ];
    final updated = current.copyWith(
      itemCount: 0,
      amount: 0,
      items: items,
      recordStatus: OrderRecordStatus.cancelled,
    );
    if (!_tables.replaceOrder(
      tableCode: tableCode,
      orderCode: orderCode,
      updatedOrder: updated,
    )) {
      return OrderChangeResult.invalidState;
    }
    _record(
      tableCode: tableCode,
      order: current,
      type: OrderChangeType.cancelOrder,
      status: OrderChangeRequestStatus.completed,
      reason: reason,
    );
    return OrderChangeResult.success;
  }

  void resetDemoData() {
    _requests.clear();
    _sequence = 0;
    notifyListeners();
  }

  OrderChangeResult _createRequest({
    required String tableCode,
    required TableOrderRound order,
    required OrderChangeType type,
    required OrderChangeMode mode,
    required String reason,
    int? itemIndex,
    int? requestedQuantity,
    String? requestedNote,
  }) {
    final normalizedReason = reason.trim();
    if (normalizedReason.length < 5) return OrderChangeResult.invalidState;
    final duplicate = _requests.any(
      (request) =>
          request.orderCode == order.code &&
          request.type == type &&
          request.itemIndex == itemIndex &&
          request.status != OrderChangeRequestStatus.completed,
    );
    if (duplicate) return OrderChangeResult.duplicate;
    final status = mode == OrderChangeMode.requestBar
        ? OrderChangeRequestStatus.pendingBar
        : OrderChangeRequestStatus.pendingApproval;
    _record(
      tableCode: tableCode,
      order: order,
      type: type,
      status: status,
      reason: normalizedReason,
      itemIndex: itemIndex,
      requestedQuantity: requestedQuantity,
      requestedNote: requestedNote,
    );
    return OrderChangeResult.success;
  }

  void _record({
    required String tableCode,
    required TableOrderRound order,
    required OrderChangeType type,
    required OrderChangeRequestStatus status,
    required String reason,
    int? itemIndex,
    int? requestedQuantity,
    String? requestedNote,
  }) {
    final actor = _session.session;
    _requests.insert(
      0,
      OrderChangeRequest(
        id: 'ORDER-CHANGE-${++_sequence}',
        tableCode: tableCode,
        orderCode: order.code,
        type: type,
        status: status,
        reason: reason.trim(),
        actorName: actor?.staffName ?? 'Thu ngân demo',
        actorCode: actor?.staffCode ?? 'NV1024',
        createdAt: DateTime.now(),
        itemIndex: itemIndex,
        itemName: itemIndex == null ? null : order.items[itemIndex].name,
        requestedQuantity: requestedQuantity,
        requestedNote: requestedNote?.trim(),
      ),
    );
    notifyListeners();
  }

  TableOrderRound? _currentOrder(String tableCode, String orderCode) {
    final table = _tables.findByCode(tableCode);
    if (table == null) return null;
    for (final order in table.orders) {
      if (order.code == orderCode) return order;
    }
    return null;
  }

  static bool _validItem(TableOrderRound order, int itemIndex) =>
      itemIndex >= 0 &&
      itemIndex < order.items.length &&
      order.items[itemIndex].status != OrderItemStatus.cancelled;

  static TableOrderRound _withRecalculatedTotals(
    TableOrderRound order,
    List<OrderItem> items,
  ) {
    final activeItems = items.where(
      (item) => item.status != OrderItemStatus.cancelled,
    );
    final itemCount = activeItems.fold<int>(
      0,
      (total, item) => total + item.quantity,
    );
    final amount = activeItems.fold<int>(
      0,
      (total, item) => total + item.totalPrice,
    );
    return order.copyWith(
      itemCount: itemCount,
      amount: amount,
      items: items,
      recordStatus: itemCount == 0
          ? OrderRecordStatus.cancelled
          : OrderRecordStatus.active,
    );
  }
}
