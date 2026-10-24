import 'package:flutter/foundation.dart';

import '../models/table_model.dart';

/// Contract for reading and updating dine-in tables.
///
/// UI code depends on this abstraction so the current demo data source can be
/// replaced by an API-backed implementation without changing screen widgets.
abstract interface class TableMapRepository implements Listenable {
  List<TableModel> get tables;

  bool get isLoading;

  String? get loadError;

  int countByStatus(TableStatus status);

  TableModel? findByCode(String code);

  Future<void> refresh();

  Future<bool> markCleaningComplete(String code);
}

/// Extended mutable contract used by the local demo workflows.
///
/// API mode intentionally depends on [TableMapRepository] until each write
/// workflow has a real backend endpoint wired end to end.
abstract interface class TableRepository implements TableMapRepository {
  bool saveSubmittedOrder({
    required String tableCode,
    required int guestCount,
    required TableOrderRound order,
  });

  bool updateOrderItemStatus({
    required String tableCode,
    required String orderCode,
    required int itemIndex,
    required OrderItemStatus expectedStatus,
    required OrderItemStatus nextStatus,
  });

  bool updateOrderBill({
    required String tableCode,
    required String orderCode,
    required TableBill bill,
  });

  bool replaceOrder({
    required String tableCode,
    required String orderCode,
    required TableOrderRound updatedOrder,
  });

  bool endGuestSession(String tableCode);

  bool moveGuestSession({
    required String sourceCode,
    required String targetCode,
  });

  bool mergeGuestSessions({
    required String sourceCode,
    required String targetCode,
  });
}
