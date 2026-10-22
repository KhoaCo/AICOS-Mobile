import 'package:flutter/foundation.dart';

import '../models/demo_table_repository.dart';
import '../models/table_model.dart';
import '../models/table_operation.dart';
import 'demo_session_repository.dart';

enum TableOperationResult {
  success,
  invalidState,
  targetUnavailable,
  insufficientSeats,
  invalidSelection,
}

class DemoTableOperationsRepository extends ChangeNotifier {
  DemoTableOperationsRepository._();

  static final instance = DemoTableOperationsRepository._();

  final _tables = DemoTableRepository.instance;
  final _session = DemoSessionRepository.instance;
  final List<TableOperationRecord> _history = [];
  final List<SplitBillDraft> _splitDrafts = [];
  final List<BillAdjustmentRequest> _adjustmentRequests = [];
  var _sequence = 0;

  List<TableOperationRecord> historyFor(String tableCode) {
    final normalized = tableCode.trim().toUpperCase();
    return List.unmodifiable(
      _history.where((record) => record.tableCodes.contains(normalized)),
    );
  }

  List<SplitBillDraft> get splitDrafts => List.unmodifiable(_splitDrafts);

  List<BillAdjustmentRequest> get adjustmentRequests =>
      List.unmodifiable(_adjustmentRequests);

  List<TableModel> moveTargetsFor(TableModel source) => _tables.tables
      .where(
        (table) =>
            table.code != source.code &&
            table.status == TableStatus.vacant &&
            !table.hasActiveGuestSession &&
            table.seatCount >= source.guestCount,
      )
      .toList(growable: false);

  List<TableModel> mergeTargetsFor(TableModel source) => _tables.tables
      .where(
        (table) =>
            table.code != source.code &&
            table.status == TableStatus.occupied &&
            table.hasActiveGuestSession &&
            table.seatCount >= source.guestCount + table.guestCount,
      )
      .toList(growable: false);

  TableOperationResult moveTable({
    required String sourceCode,
    required String targetCode,
  }) {
    final source = _tables.findByCode(sourceCode);
    final target = _tables.findByCode(targetCode);
    if (source == null || target == null) {
      return TableOperationResult.invalidState;
    }
    if (target.status != TableStatus.vacant || target.hasActiveGuestSession) {
      return TableOperationResult.targetUnavailable;
    }
    if (source.guestCount > target.seatCount) {
      return TableOperationResult.insufficientSeats;
    }
    if (!_tables.moveGuestSession(
      sourceCode: source.code,
      targetCode: target.code,
    )) {
      return TableOperationResult.invalidState;
    }
    _record(
      type: TableOperationType.move,
      status: TableOperationStatus.completed,
      tableCodes: [source.code, target.code],
      summary: 'Chuyển phiên từ ${source.code} sang ${target.code}',
    );
    return TableOperationResult.success;
  }

  TableOperationResult mergeTables({
    required String sourceCode,
    required String targetCode,
  }) {
    final source = _tables.findByCode(sourceCode);
    final target = _tables.findByCode(targetCode);
    if (source == null || target == null) {
      return TableOperationResult.invalidState;
    }
    if (target.status != TableStatus.occupied ||
        !target.hasActiveGuestSession) {
      return TableOperationResult.targetUnavailable;
    }
    if (source.guestCount + target.guestCount > target.seatCount) {
      return TableOperationResult.insufficientSeats;
    }
    if (!_tables.mergeGuestSessions(
      sourceCode: source.code,
      targetCode: target.code,
    )) {
      return TableOperationResult.invalidState;
    }
    _record(
      type: TableOperationType.merge,
      status: TableOperationStatus.completed,
      tableCodes: [source.code, target.code],
      summary: 'Ghép phiên ${source.code} vào ${target.code}',
    );
    return TableOperationResult.success;
  }

  TableOperationResult createSplitDraft({
    required String tableCode,
    required List<SplitBillLine> lines,
  }) {
    final table = _tables.findByCode(tableCode);
    if (table == null || table.status != TableStatus.occupied) {
      return TableOperationResult.invalidState;
    }
    if (lines.isEmpty) return TableOperationResult.invalidSelection;

    var amount = 0;
    for (final line in lines) {
      final order = _findOrder(table, line.orderCode);
      if (order == null ||
          order.bill?.paymentStatus != PaymentStatus.unpaid ||
          line.itemIndex < 0 ||
          line.itemIndex >= order.items.length) {
        return TableOperationResult.invalidSelection;
      }
      final item = order.items[line.itemIndex];
      if (line.quantity <= 0 ||
          line.quantity > item.quantity ||
          line.unitPrice != item.unitPrice) {
        return TableOperationResult.invalidSelection;
      }
      amount += line.amount;
    }
    if (amount <= 0 || amount >= table.unpaidAmount) {
      return TableOperationResult.invalidSelection;
    }

    final now = DateTime.now();
    final id = _nextId('SPLIT');
    _splitDrafts.add(
      SplitBillDraft(
        id: id,
        tableCode: table.code,
        lines: List.unmodifiable(lines),
        amount: amount,
        createdAt: now,
      ),
    );
    _record(
      id: id,
      type: TableOperationType.splitBill,
      status: TableOperationStatus.draft,
      tableCodes: [table.code],
      summary: 'Tạo bản nháp tách bill ${_money(amount)}',
      createdAt: now,
    );
    return TableOperationResult.success;
  }

  TableOperationResult requestBillAdjustment({
    required String tableCode,
    required String orderCode,
    required int amount,
    required String reason,
  }) {
    final table = _tables.findByCode(tableCode);
    final order = table == null ? null : _findOrder(table, orderCode);
    if (table == null ||
        order == null ||
        order.bill?.paymentStatus != PaymentStatus.unpaid) {
      return TableOperationResult.invalidState;
    }
    final normalizedReason = reason.trim();
    if (amount == 0 ||
        normalizedReason.length < 5 ||
        order.amount + amount < 0) {
      return TableOperationResult.invalidSelection;
    }

    final now = DateTime.now();
    final id = _nextId('ADJUST');
    _adjustmentRequests.add(
      BillAdjustmentRequest(
        id: id,
        tableCode: table.code,
        orderCode: order.code,
        amount: amount,
        reason: normalizedReason,
        createdAt: now,
      ),
    );
    _record(
      id: id,
      type: TableOperationType.adjustBill,
      status: TableOperationStatus.pendingApproval,
      tableCodes: [table.code],
      summary:
          'Yêu cầu điều chỉnh ${order.code}: ${amount > 0 ? '+' : ''}${_money(amount)} · $normalizedReason',
      createdAt: now,
    );
    return TableOperationResult.success;
  }

  void recordEndSession(String tableCode) {
    _record(
      type: TableOperationType.endSession,
      status: TableOperationStatus.completed,
      tableCodes: [tableCode.toUpperCase()],
      summary: 'Kết thúc phiên phục vụ bàn ${tableCode.toUpperCase()}',
    );
  }

  void resetDemoData() {
    _history.clear();
    _splitDrafts.clear();
    _adjustmentRequests.clear();
    _sequence = 0;
    notifyListeners();
  }

  TableOrderRound? _findOrder(TableModel table, String code) {
    for (final order in table.orders) {
      if (order.code == code) return order;
    }
    return null;
  }

  void _record({
    String? id,
    required TableOperationType type,
    required TableOperationStatus status,
    required List<String> tableCodes,
    required String summary,
    DateTime? createdAt,
  }) {
    final actor = _session.session;
    _history.insert(
      0,
      TableOperationRecord(
        id: id ?? _nextId('OP'),
        type: type,
        status: status,
        tableCodes: List.unmodifiable(tableCodes),
        summary: summary,
        actorName: actor?.staffName ?? 'Thu ngân demo',
        actorCode: actor?.staffCode ?? 'NV1024',
        createdAt: createdAt ?? DateTime.now(),
      ),
    );
    notifyListeners();
  }

  String _nextId(String prefix) => '$prefix-${++_sequence}';

  static String _money(int value) {
    final sign = value < 0 ? '-' : '';
    final digits = value.abs().toString();
    return '$sign${digits.replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
  }
}
