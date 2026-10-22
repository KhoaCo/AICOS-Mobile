enum OrderChangeType { modifyItem, cancelItem, cancelOrder }

enum OrderChangeRequestStatus { completed, pendingBar, pendingApproval }

class OrderChangeRequest {
  const OrderChangeRequest({
    required this.id,
    required this.tableCode,
    required this.orderCode,
    required this.type,
    required this.status,
    required this.reason,
    required this.actorName,
    required this.actorCode,
    required this.createdAt,
    this.itemIndex,
    this.itemName,
    this.requestedQuantity,
    this.requestedNote,
  });

  final String id;
  final String tableCode;
  final String orderCode;
  final OrderChangeType type;
  final OrderChangeRequestStatus status;
  final String reason;
  final String actorName;
  final String actorCode;
  final DateTime createdAt;
  final int? itemIndex;
  final String? itemName;
  final int? requestedQuantity;
  final String? requestedNote;
}

extension OrderChangeTypeLabel on OrderChangeType {
  String get label => switch (this) {
    OrderChangeType.modifyItem => 'Sửa món',
    OrderChangeType.cancelItem => 'Hủy món',
    OrderChangeType.cancelOrder => 'Hủy order',
  };
}

extension OrderChangeRequestStatusLabel on OrderChangeRequestStatus {
  String get label => switch (this) {
    OrderChangeRequestStatus.completed => 'Đã thực hiện',
    OrderChangeRequestStatus.pendingBar => 'Chờ Bar xử lý',
    OrderChangeRequestStatus.pendingApproval => 'Chờ Bar/Quản lý duyệt',
  };
}
