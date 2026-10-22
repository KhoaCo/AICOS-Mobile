enum TableOperationType { move, merge, splitBill, adjustBill, endSession }

enum TableOperationStatus { completed, draft, pendingApproval }

class TableOperationRecord {
  const TableOperationRecord({
    required this.id,
    required this.type,
    required this.status,
    required this.tableCodes,
    required this.summary,
    required this.actorName,
    required this.actorCode,
    required this.createdAt,
  });

  final String id;
  final TableOperationType type;
  final TableOperationStatus status;
  final List<String> tableCodes;
  final String summary;
  final String actorName;
  final String actorCode;
  final DateTime createdAt;
}

class SplitBillLine {
  const SplitBillLine({
    required this.orderCode,
    required this.itemIndex,
    required this.itemName,
    required this.quantity,
    required this.unitPrice,
  });

  final String orderCode;
  final int itemIndex;
  final String itemName;
  final int quantity;
  final int unitPrice;

  int get amount => quantity * unitPrice;
}

class SplitBillDraft {
  const SplitBillDraft({
    required this.id,
    required this.tableCode,
    required this.lines,
    required this.amount,
    required this.createdAt,
  });

  final String id;
  final String tableCode;
  final List<SplitBillLine> lines;
  final int amount;
  final DateTime createdAt;
}

class BillAdjustmentRequest {
  const BillAdjustmentRequest({
    required this.id,
    required this.tableCode,
    required this.orderCode,
    required this.amount,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String tableCode;
  final String orderCode;
  final int amount;
  final String reason;
  final DateTime createdAt;
}

extension TableOperationTypeLabel on TableOperationType {
  String get label => switch (this) {
    TableOperationType.move => 'Chuyển bàn',
    TableOperationType.merge => 'Ghép bàn',
    TableOperationType.splitBill => 'Tách bill',
    TableOperationType.adjustBill => 'Điều chỉnh bill',
    TableOperationType.endSession => 'Kết thúc phiên',
  };
}

extension TableOperationStatusLabel on TableOperationStatus {
  String get label => switch (this) {
    TableOperationStatus.completed => 'Đã hoàn tất',
    TableOperationStatus.draft => 'Bản nháp',
    TableOperationStatus.pendingApproval => 'Chờ duyệt',
  };
}
