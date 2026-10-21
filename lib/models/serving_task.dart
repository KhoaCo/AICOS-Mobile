import 'table_model.dart';

class ServingTask {
  const ServingTask({
    required this.tableCode,
    required this.orderCode,
    required this.itemIndex,
    required this.item,
    required this.orderedAt,
    required this.barStatus,
    this.assignee,
    this.orderedBy,
    this.sentToBarAt,
    this.barCompletedAt,
    this.claimedAt,
    this.servedAt,
    this.billCode,
    this.billPrintStatus,
    this.paymentStatus,
  });

  final String tableCode;
  final String orderCode;
  final int itemIndex;
  final OrderItem item;
  final String? assignee;
  final String? orderedBy;
  final String orderedAt;
  final String? sentToBarAt;
  final String? barCompletedAt;
  final String? claimedAt;
  final String? servedAt;
  final BarOrderStatus barStatus;
  final String? billCode;
  final BillPrintStatus? billPrintStatus;
  final PaymentStatus? paymentStatus;

  String get id => '$tableCode|$orderCode|$itemIndex';
}

enum ServingActionResult { success, alreadyClaimed, invalidState }
