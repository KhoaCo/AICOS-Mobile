import 'main_operations.dart';

/// What the Backend says about merging a table into another one, before anything moves.
class MergeCheck {
  MergeCheck.fromJson(JsonObject json)
    : sessionId = json['sessionId'] as String,
      sourceSessionId = json['sourceSessionId'] as String,
      eligible = json['eligible'] as bool,
      reasons = [for (final r in (json['reasons'] as List? ?? const [])) '$r'],
      sourceOrders = json['sourceOrders'] is int
          ? json['sourceOrders'] as int
          : 0,
      sourceAmount = money(json['sourceAmount']) {
    // A merge that is allowed has no reason against it, and one that is not says why.
    if (eligible != reasons.isEmpty) {
      throw const FormatException('Kết quả kiểm tra gộp bàn không hợp lệ.');
    }
  }

  final String sessionId, sourceSessionId;
  final bool eligible;
  final List<String> reasons;
  final int sourceOrders;
  final int sourceAmount;
}

/// The Backend's answer to a merge: the orders now belong to [sessionId] and the source session is closed.
class MergeResult {
  MergeResult.fromJson(JsonObject json)
    : sessionId = json['sessionId'] as String,
      tableId = json['tableId'] as String,
      tableCode = json['tableCode'] as String,
      sourceSessionId = json['sourceSessionId'] as String,
      sourceTableCode = json['sourceTableCode'] as String,
      orders = json['orders'] is int ? json['orders'] as int : 0,
      operationId = json['operationId'] as String,
      syncStatus = json['syncStatus'] as String {
    if (!{'COMPLETED', 'PENDING_SYNC'}.contains(syncStatus)) {
      throw const FormatException('Kết quả gộp bàn không hợp lệ.');
    }
  }

  final String sessionId, tableId, tableCode;
  final String sourceSessionId, sourceTableCode;
  final int orders;
  final String operationId, syncStatus;

  /// The merge is saved; the Bar has not been told yet (the system keeps trying, nobody has to press anything).
  bool get pending => syncStatus == 'PENDING_SYNC';
}

/// The Backend's answer to moving chosen orders to another table: those orders now sit in [targetSessionId] with their own bill.
class MoveOrdersResult {
  MoveOrdersResult.fromJson(JsonObject json)
    : sourceSessionId = json['sourceSessionId'] as String,
      sourceTableCode = json['sourceTableCode'] as String,
      targetSessionId = json['targetSessionId'] as String,
      tableId = json['tableId'] as String,
      tableCode = json['tableCode'] as String,
      orders = json['orders'] is int ? json['orders'] as int : 0,
      openedTarget = json['openedTarget'] == true,
      operationId = json['operationId'] as String,
      syncStatus = json['syncStatus'] as String {
    if (!{'COMPLETED', 'PENDING_SYNC'}.contains(syncStatus)) {
      throw const FormatException('Kết quả chuyển đơn không hợp lệ.');
    }
  }

  final String sourceSessionId, sourceTableCode;
  final String targetSessionId, tableId, tableCode;
  final int orders;

  /// The target was a free table: a session was opened there.
  final bool openedTarget;
  final String operationId, syncStatus;

  /// Saved; the Bar has not been told yet (the system keeps trying, nobody has to press anything).
  bool get pending => syncStatus == 'PENDING_SYNC';
}

/// The Backend's answer to moving served items to another table: [units] cups now sit at [tableCode] with their own bill.
class MoveItemsResult {
  MoveItemsResult.fromJson(JsonObject json)
    : sourceSessionId = json['sourceSessionId'] as String,
      sourceTableCode = json['sourceTableCode'] as String,
      targetSessionId = json['targetSessionId'] as String,
      tableId = json['tableId'] as String,
      tableCode = json['tableCode'] as String,
      units = json['units'] is int ? json['units'] as int : 0,
      orders = json['orders'] is int ? json['orders'] as int : 0,
      openedTarget = json['openedTarget'] == true,
      operationId = json['operationId'] as String,
      syncStatus = json['syncStatus'] as String {
    if (!{'COMPLETED', 'PENDING_SYNC'}.contains(syncStatus)) {
      throw const FormatException('Kết quả tách món không hợp lệ.');
    }
  }

  final String sourceSessionId, sourceTableCode;
  final String targetSessionId, tableId, tableCode;
  final int units, orders;
  final bool openedTarget;
  final String operationId, syncStatus;

  /// Saved; the bar's tickets for the new orders are still being made (nobody has to press anything).
  bool get pending => syncStatus == 'PENDING_SYNC';
}
