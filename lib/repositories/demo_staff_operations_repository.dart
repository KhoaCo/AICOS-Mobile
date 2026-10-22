import 'package:flutter/foundation.dart';

import '../models/demo_table_repository.dart';
import '../models/home_dashboard_data.dart';
import '../models/qr_order_request.dart';
import '../models/serving_task.dart';
import '../models/table_model.dart';
import 'demo_notification_repository.dart';
import 'demo_serving_repository.dart';

class DemoStaffOperationsRepository extends ChangeNotifier {
  DemoStaffOperationsRepository._()
    : _supportRequests = List.of(HomeDashboardData.supportRequests),
      _qrOrders = DemoQrOrders.build() {
    _tables.addListener(_relayChanges);
    _serving.addListener(_relayChanges);
    _notifications.addListener(_relayChanges);
  }

  static final instance = DemoStaffOperationsRepository._();

  final DemoTableRepository _tables = DemoTableRepository.instance;
  final DemoServingRepository _serving = DemoServingRepository.instance;
  final DemoNotificationRepository _notifications =
      DemoNotificationRepository.instance;
  final List<SupportRequest> _supportRequests;
  final List<QrOrderRequest> _qrOrders;

  List<TableModel> get tables => _tables.tables;
  List<ServingTask> get orderItems => _serving.tasks;
  List<SupportRequest> get supportRequests =>
      List.unmodifiable(_supportRequests);
  List<QrOrderRequest> get qrOrders => List.unmodifiable(_qrOrders);
  int get unreadNotificationCount => _notifications.unreadCount;

  int get pendingSupportCount => _supportRequests
      .where((request) => request.status == SupportRequestStatus.pending)
      .length;

  int get occupiedTableCount => _tables.countByStatus(TableStatus.occupied);
  int get totalTableCount => _tables.tables.length;

  int get newGuestTableCount => _tables.tables.where((table) {
    final duration = table.servingDuration();
    return table.status == TableStatus.occupied &&
        duration != null &&
        duration <= const Duration(minutes: 15);
  }).length;

  List<ServingTask> get readyItems => _serving.tasks
      .where((task) => task.item.status == OrderItemStatus.ready)
      .toList();

  List<TableModel> get pendingPaymentTables => _tables.tables
      .where(
        (table) =>
            table.status == TableStatus.occupied && table.unpaidAmount > 0,
      )
      .toList();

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
