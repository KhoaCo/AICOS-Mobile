import 'package:flutter/foundation.dart';

import '../models/demo_table_repository.dart';
import '../models/home_dashboard_data.dart';
import '../models/qr_order_request.dart';
import '../models/serving_task.dart';
import '../models/table_model.dart';
import 'demo_notification_repository.dart';
import 'demo_order_change_repository.dart';
import 'demo_serving_repository.dart';
import 'staff_operations_repository.dart';

class DemoStaffOperationsRepository extends ChangeNotifier
    implements StaffOperationsRepository {
  DemoStaffOperationsRepository._()
    : _supportRequests = List.of(HomeDashboardData.supportRequests),
      _qrOrders = DemoQrOrders.build() {
    _tables.addListener(_relayChanges);
    _serving.addListener(_relayChanges);
    _notifications.addListener(_relayChanges);
    _orderChanges.addListener(_relayChanges);
  }

  static final instance = DemoStaffOperationsRepository._();

  final DemoTableRepository _tables = DemoTableRepository.instance;
  final DemoServingRepository _serving = DemoServingRepository.instance;
  final DemoNotificationRepository _notifications =
      DemoNotificationRepository.instance;
  final DemoOrderChangeRepository _orderChanges =
      DemoOrderChangeRepository.instance;
  final List<SupportRequest> _supportRequests;
  final List<QrOrderRequest> _qrOrders;

  @override
  bool get isLoading => false;

  @override
  String? get loadError => null;

  @override
  bool get supportsQrOrders => true;

  @override
  bool get supportsSupportRequests => true;

  @override
  bool get supportsPaymentQueue => true;

  @override
  bool get supportsReadyItems => true;

  @override
  bool get supportsTableOperations => true;

  @override
  List<TableModel> get tables => _tables.tables;

  @override
  List<ServingTask> get orderItems => _serving.tasks;

  @override
  List<SupportRequest> get supportRequests =>
      List.unmodifiable(_supportRequests);

  @override
  List<QrOrderRequest> get qrOrders => List.unmodifiable(_qrOrders);

  @override
  int get unreadNotificationCount => _notifications.unreadCount;

  @override
  TableModel? findTableByCode(String code) => _tables.findByCode(code);

  @override
  int get pendingSupportCount => _supportRequests
      .where((request) => request.status == SupportRequestStatus.pending)
      .length;

  @override
  int get occupiedTableCount => _tables.countByStatus(TableStatus.occupied);

  @override
  int get totalTableCount => _tables.tables.length;

  @override
  int get newGuestTableCount => _tables.tables.where((table) {
    final duration = table.servingDuration();
    return table.status == TableStatus.occupied &&
        duration != null &&
        duration <= const Duration(minutes: 15);
  }).length;

  @override
  List<ServingTask> get readyItems => _serving.tasks
      .where((task) => task.item.status == OrderItemStatus.ready)
      .toList();

  @override
  List<TableModel> get pendingPaymentTables => _tables.tables
      .where(
        (table) =>
            table.status == TableStatus.occupied && table.unpaidAmount > 0,
      )
      .toList();

  @override
  TableOperationalStatus? operationalStatusFor(TableModel table) {
    if (table.status != TableStatus.occupied) return null;
    if (_orderChanges.pendingCountForTable(table.code) > 0) {
      return TableOperationalStatus.changeRequest;
    }

    final activeOrders = table.orders
        .where((order) => !order.isCancelled)
        .toList();
    final activeItems = activeOrders
        .expand((order) => order.items)
        .where((item) => item.status != OrderItemStatus.cancelled)
        .toList();
    final bills = activeOrders.map((order) => order.bill).nonNulls.toList();

    if (bills.any(
      (bill) => bill.paymentStatus == PaymentStatus.awaitingConfirmation,
    )) {
      return TableOperationalStatus.paymentPending;
    }
    if (activeItems.any(
      (item) =>
          item.status == OrderItemStatus.ready ||
          item.status == OrderItemStatus.serving,
    )) {
      return TableOperationalStatus.readyToServe;
    }
    if (activeItems.any((item) => item.status == OrderItemStatus.preparing)) {
      return TableOperationalStatus.preparing;
    }
    if (activeItems.any((item) => item.status == OrderItemStatus.waiting) ||
        activeOrders.any(
          (order) => order.barStatus == BarOrderStatus.waiting,
        )) {
      return TableOperationalStatus.waitingBar;
    }

    final allPaid =
        activeOrders.isNotEmpty &&
        activeOrders.every((order) {
          final status = order.bill?.paymentStatus;
          return status == PaymentStatus.paid || status == PaymentStatus.closed;
        });
    if (allPaid) return TableOperationalStatus.paid;

    final preparationCompleted =
        activeOrders.isNotEmpty &&
        activeOrders.every(
          (order) => order.barStatus == BarOrderStatus.completed,
        );
    if (preparationCompleted) return TableOperationalStatus.paymentPending;
    return null;
  }

  @override
  int countByOperationalStatus(TableOperationalStatus status) => _tables.tables
      .where((table) => operationalStatusFor(table) == status)
      .length;

  @override
  List<BarOrder> get barOrders {
    final result = <BarOrder>[];
    for (final table in _tables.tables) {
      for (final order in table.orders) {
        if (order.isCancelled || order.barStatus == BarOrderStatus.completed) {
          continue;
        }
        final names = order.items
            .take(2)
            .map((item) => '${item.quantity}× ${item.name}')
            .join(', ');
        result.add(
          BarOrder(
            tableCode: table.code,
            orderCode: order.code,
            status: order.barStatus.label,
            summary: names.isEmpty ? '${order.itemCount} món' : names,
            timeLabel: order.orderedAt,
            isPreparing: order.barStatus == BarOrderStatus.preparing,
          ),
        );
      }
    }
    return result;
  }

  @override
  bool acceptSupportRequest(int index) {
    if (index < 0 || index >= _supportRequests.length) return false;
    final request = _supportRequests[index];
    if (request.status == SupportRequestStatus.accepted) return false;
    _supportRequests[index] = request.copyWith(
      status: SupportRequestStatus.accepted,
    );
    notifyListeners();
    return true;
  }

  @override
  bool acceptQrOrder(String code) {
    final index = _qrOrders.indexWhere((order) => order.code == code);
    if (index < 0 || _qrOrders[index].status == QrOrderStatus.accepted) {
      return false;
    }
    _qrOrders[index] = _qrOrders[index].copyWith(
      status: QrOrderStatus.accepted,
    );
    notifyListeners();
    return true;
  }

  @override
  Future<void> refresh() async {}

  void resetDemoData() {
    _supportRequests
      ..clear()
      ..addAll(HomeDashboardData.supportRequests);
    _qrOrders
      ..clear()
      ..addAll(DemoQrOrders.build());
    notifyListeners();
  }

  void _relayChanges() => notifyListeners();
}
