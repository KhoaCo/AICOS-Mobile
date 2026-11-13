import 'package:flutter/foundation.dart';

import '../models/order_change_request.dart';
import '../models/staff_session.dart';
import '../models/table_model.dart';
import '../models/table_operation.dart';
import '../repositories/demo_billing_repository.dart';
import '../repositories/demo_order_change_repository.dart';
import '../repositories/demo_session_repository.dart';
import '../repositories/demo_table_operations_repository.dart';
import '../repositories/demo_table_detail_repository.dart';
import '../repositories/table_detail_repository.dart';
import '../repositories/table_repository.dart';

class TableDetailController extends ChangeNotifier {
  TableDetailController({
    required this.tableCode,
    TableDetailRepository? repository,
    TableRepository? tables,
  }) : _repository =
           repository ??
           DemoTableDetailRepository(tableCode: tableCode, tables: tables) {
    _repository.addListener(_relayChanges);
    _orderChanges.addListener(_relayChanges);
  }

  final String tableCode;
  final TableDetailRepository _repository;
  final DemoBillingRepository _billing = DemoBillingRepository.instance;
  final DemoOrderChangeRepository _orderChanges =
      DemoOrderChangeRepository.instance;
  final DemoTableOperationsRepository _operations =
      DemoTableOperationsRepository.instance;
  final DemoSessionRepository _session = DemoSessionRepository.instance;

  TableModel? get table => _repository.table;
  TableDetailRepository get detailRepository => _repository;

  bool get isLoading => _repository.isLoading;

  String? get loadError => _repository.loadError;

  bool get supportsMutations => _repository.supportsMutations;

  Future<void> refresh() => _repository.refresh();

  bool get canManagePayments =>
      supportsMutations && _session.can(StaffPermission.paymentConfirm);

  bool get canManageTableOperations =>
      supportsMutations && _session.can(StaffPermission.tableOperations);

  int get pendingOrderChangeCount =>
      supportsMutations ? _orderChanges.pendingCountForTable(tableCode) : 0;

  List<TableModel> moveTargetsFor(TableModel source) =>
      _operations.moveTargetsFor(source);

  List<TableModel> mergeTargetsFor(TableModel source) =>
      _operations.mergeTargetsFor(source);

  List<TableOperationRecord> operationHistory() =>
      _operations.historyFor(tableCode);

  List<OrderChangeRequest> orderHistory(String orderCode) =>
      _orderChanges.historyFor(orderCode);

  TableOperationResult moveTable(String targetCode) =>
      _operations.moveTable(sourceCode: tableCode, targetCode: targetCode);

  TableOperationResult mergeTable(String targetCode) =>
      _operations.mergeTables(sourceCode: tableCode, targetCode: targetCode);

  TableOperationResult createSplitDraft(List<SplitBillLine> lines) =>
      _operations.createSplitDraft(tableCode: tableCode, lines: lines);

  TableOperationResult requestBillAdjustment({
    required String orderCode,
    required int amount,
    required String reason,
  }) => _operations.requestBillAdjustment(
    tableCode: tableCode,
    orderCode: orderCode,
    amount: amount,
    reason: reason,
  );

  bool endSession() {
    if (!_billing.endSession(tableCode)) return false;
    _operations.recordEndSession(tableCode);
    return true;
  }

  BillingActionResult requestPayment(TableOrderRound order) =>
      _billing.requestPayment(tableCode: tableCode, order: order);

  BillingActionResult confirmPayment(TableOrderRound order) =>
      _billing.confirmPayment(tableCode: tableCode, order: order);

  Future<BillingActionResult> issueAndPrint(TableOrderRound order) =>
      _billing.issueAndPrint(tableCode: tableCode, order: order);

  BillingActionResult closeBill(TableOrderRound order) =>
      _billing.closeBill(tableCode: tableCode, order: order);

  OrderChangeResult updateItem({
    required TableOrderRound order,
    required int itemIndex,
    required int quantity,
    required String note,
    required String reason,
  }) => _orderChanges.updateItem(
    tableCode: tableCode,
    orderCode: order.code,
    itemIndex: itemIndex,
    quantity: quantity,
    note: note,
    reason: reason,
  );

  OrderChangeResult cancelItem({
    required TableOrderRound order,
    required int itemIndex,
    required String reason,
  }) => _orderChanges.cancelItem(
    tableCode: tableCode,
    orderCode: order.code,
    itemIndex: itemIndex,
    reason: reason,
  );

  OrderChangeResult cancelOrder({
    required TableOrderRound order,
    required String reason,
  }) => _orderChanges.cancelOrder(
    tableCode: tableCode,
    orderCode: order.code,
    reason: reason,
  );

  @override
  void dispose() {
    _repository.removeListener(_relayChanges);
    _repository.dispose();
    _orderChanges.removeListener(_relayChanges);
    super.dispose();
  }

  void _relayChanges() => notifyListeners();
}
