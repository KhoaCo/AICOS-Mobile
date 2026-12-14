import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/table_merge.dart';
import '../services/main_backend_client.dart';
import '../utils/request_id.dart';
import 'desktop_cashier_controller.dart';
import 'desktop_order_move_controller.dart';

/// One served cup line the cashier may take to another table.
class MovableItem {
  const MovableItem({
    required this.id,
    required this.orderCode,
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });
  final String id, orderCode, name;
  final int quantity, unitPrice;
}

/// "Tách món sang bàn khác": the cashier ticks served items (and how many of each) and a table receives them with their own bill.
/// Only served, unpaid orders without a discount can be split; at least one cup stays. The Backend decides, this only asks.
class DesktopItemMoveController extends ChangeNotifier {
  DesktopItemMoveController(this.cashier);
  final DesktopCashierController cashier;

  bool busy = false;
  String? problem;

  /// Item id to the number of cups that leave.
  final Map<String, int> chosen = {};
  MainTableSession? targetSession;
  MainDiningTable? freeTarget;
  MoveItemsResult? result;
  bool _disposed = false;
  final Map<String, String> _keys = {};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Served, unpaid, undiscounted orders of the session: their lines can be split.
  List<MovableItem> movable() => [
    for (final o in cashier.sessionOrders)
      if (!o.isVoid &&
          o.deliveredAt != null &&
          o.paymentStatus == 'Unpaid' &&
          o.fulfillmentMode == 'WholeOrder' &&
          (o.discountAmount ?? 0) == 0)
        for (final i in o.items)
          if (i['id'] is String && i['quantity'] is int)
            MovableItem(
              id: i['id'] as String,
              orderCode: o.code,
              name: '${i['productName'] ?? 'Món'}',
              quantity: i['quantity'] as int,
              unitPrice: i['unitPrice'] is num
                  ? (i['unitPrice'] as num).round()
                  : 0,
            ),
  ];

  int get totalCups => cashier.sessionOrders
      .where((o) => !o.isVoid)
      .fold(
        0,
        (sum, o) =>
            sum + o.items.fold(0, (s, i) => s + (i['quantity'] as int? ?? 0)),
      );
  int get chosenCups => chosen.values.fold(0, (a, b) => a + b);
  int get chosenAmount {
    var sum = 0;
    for (final item in movable()) {
      sum += (chosen[item.id] ?? 0) * item.unitPrice;
    }
    return sum;
  }

  bool get leavesSomething => chosenCups < totalCups;
  bool get ready =>
      chosen.isNotEmpty &&
      leavesSomething &&
      (targetSession != null || freeTarget != null);

  static String reasonText(String code) => switch (code) {
    'split.not_served' =>
      'Chỉ tách được món đã giao cho khách. Đơn chưa giao thì chờ giao xong hoặc dùng Chuyển đơn.',
    'split.order_discount' =>
      'Đơn đang có giảm giá nên chưa tách món được. Bỏ giảm giá trước.',
    'split.admission_off' =>
      'Hệ thống chưa bật ghi nhận phiếu pha chế cho đơn mới nên chưa tách món được.',
    'move.item_not_found' =>
      'Một món đã đổi hoặc không còn ở bàn này. Tải lại rồi chọn lại.',
    'move.all_orders' =>
      'Phải còn lại ít nhất một ly ở bàn này. Muốn chuyển hết thì dùng Chuyển bàn hoặc Gộp bàn.',
    _ => DesktopOrderMoveController.reasonText(code),
  };

  String _reason(MainBackendException e) {
    final code = e.errorCode;
    if (code != null && code.isNotEmpty) return reasonText(code);
    return switch (e.statusCode) {
      403 => 'Tài khoản không đủ quyền tách món.',
      409 => 'Bàn đã thay đổi. Tải lại rồi chọn lại.',
      404 || 503 =>
        'Hệ thống chưa có hoặc chưa bật tách món sang bàn khác (hệ thống chưa cập nhật). Chưa có gì bị thay đổi.',
      _ => 'Chưa tách được món. Thử lại sau ít giây.',
    };
  }

  static const _noAnswer =
      'Chưa biết kết quả tách món. Bấm Tách lại: hệ thống không tách hai lần.';

  Future<void> load(String sessionId) async {
    busy = true;
    problem = null;
    _notify();
    try {
      await cashier.loadTables();
      if (!cashier.sessions.any((s) => s.id == sessionId)) {
        problem = 'Phiên bàn đã thay đổi. Tải lại sơ đồ bàn trước khi tách.';
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  List<MainTableSession> sessionTargets(String sessionId) => [
    for (final s in cashier.sessions)
      if (s.id != sessionId) s,
  ];

  List<MainDiningTable> freeTargets(MainDiningTable source) => [
    for (final t in cashier.tables)
      if (t.id != source.id &&
          t.branchId == source.branchId &&
          t.status == 'Available' &&
          cashier.sessionOf(t) == null)
        t,
  ];

  /// Changes how many cups of [item] leave, between none and all of them.
  void setCups(MovableItem item, int cups) {
    if (busy) return;
    final n = cups.clamp(0, item.quantity);
    if (n == 0) {
      chosen.remove(item.id);
    } else {
      chosen[item.id] = n;
    }
    problem = null;
    _notify();
  }

  void pickSession(MainTableSession s) {
    if (busy) return;
    targetSession = s;
    freeTarget = null;
    problem = null;
    _notify();
  }

  void pickFree(MainDiningTable t) {
    if (busy) return;
    freeTarget = t;
    targetSession = null;
    problem = null;
    _notify();
  }

  String _pair(String source) {
    final ids = chosen.keys.toList()..sort();
    return '$source|${[for (final id in ids) '$id:${chosen[id]}'].join(',')}|${targetSession?.id ?? freeTarget?.id}';
  }

  Future<bool> move(MainTableSession source) async {
    if (busy || !ready) return false;
    final pair = _pair(source.id);
    final key = _keys.putIfAbsent(pair, newRequestId);
    busy = true;
    problem = null;
    _notify();
    try {
      final answer = await cashier.operations.moveItems(
        source: source,
        quantities: Map.of(chosen),
        key: key,
        targetSession: targetSession,
        freeTable: freeTarget,
      );
      _keys.remove(pair);
      result = answer;
      busy = false;
      await cashier.loadTables();
      return true;
    } on SessionExpiredException {
      cashier.onExpired?.call();
    } on MainBackendException catch (e) {
      final refused = {400, 403, 404, 409, 422, 503}.contains(e.statusCode);
      if (refused) _keys.remove(pair);
      problem = refused ? _reason(e) : _noAnswer;
    } on AuthenticationException catch (e) {
      problem = e.message;
    } catch (_) {
      problem = _noAnswer;
    } finally {
      busy = false;
      _notify();
    }
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
