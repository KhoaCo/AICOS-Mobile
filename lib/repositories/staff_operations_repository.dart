import 'package:flutter/foundation.dart';

import '../models/home_dashboard_data.dart';
import '../models/qr_order_request.dart';
import '../models/serving_task.dart';
import '../models/table_model.dart';

/// Read/action boundary used by the Home and Table dashboards.
abstract interface class StaffOperationsRepository implements Listenable {
  bool get isLoading;
  String? get loadError;
  bool get supportsQrOrders;
  bool get supportsSupportRequests;
  bool get supportsPaymentQueue;
  bool get supportsReadyItems;
  bool get supportsTableOperations;

  List<TableModel> get tables;
  List<ServingTask> get orderItems;
  List<SupportRequest> get supportRequests;
  List<QrOrderRequest> get qrOrders;
  List<ServingTask> get readyItems;
  List<TableModel> get pendingPaymentTables;
  List<BarOrder> get barOrders;

  int get unreadNotificationCount;
  int get pendingSupportCount;
  int get occupiedTableCount;
  int get totalTableCount;
  int get newGuestTableCount;

  TableModel? findTableByCode(String code);

  TableOperationalStatus? operationalStatusFor(TableModel table);

  int countByOperationalStatus(TableOperationalStatus status);

  Future<void> refresh();

  bool acceptSupportRequest(int index);

  bool acceptQrOrder(String code);
}
