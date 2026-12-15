import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/table_merge.dart';
import '../services/main_backend_client.dart';
import '../utils/request_id.dart';
import 'desktop_cashier_controller.dart';
import 'desktop_table_merge_controller.dart';

/// "Chuyển đơn sang bàn khác": the cashier picks whole orders (rounds) of the table and moves them to another table with its own bill,
/// either a table that has guests or a free one (a session is opened there). At least one order stays behind.
class DesktopOrderMoveController extends ChangeNotifier {
  DesktopOrderMoveController(this.cashier);
  final DesktopCashierController cashier;

  bool busy = false;
  String? problem;

  /// The orders ticked to leave.
  final Set<String> selected = {};

  /// The table that receives them: a table with guests, or a free table (exactly one of the two).
  MainTableSession? targetSession;
  MainDiningTable? freeTarget;
  MoveOrdersResult? result;
  bool _disposed = false;

  /// One key per exact request: a lost answer is retried with the same key and never moves twice.
  final Map<String, String> _keys = {};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Orders that can still move: alive, unpaid, not finished, whole-order mode.
  List<MainOrder> movable() => [
    for (final o in cashier.sessionOrders)
      if (!o.isVoid &&
          o.paymentStatus == 'Unpaid' &&
          o.status != 'Completed' &&
          o.fulfillmentMode == 'WholeOrder')
        o,
  ];

  /// Alive orders of the session: at least one must stay.
  int get liveCount => cashier.sessionOrders.where((o) => !o.isVoid).length;

  bool get leavesSomething => selected.length < liveCount;
  bool get ready =>
      selected.isNotEmpty &&
      leavesSomething &&
      (targetSession != null || freeTarget != null);

  /// The words for a refusal code, shared with the merge.
  static String reasonText(String code) => switch (code) {
    'move.all_orders' =>
      'Phải còn lại ít nhất một đơn ở bàn này. Muốn chuyển hết thì dùng Chuyển bàn hoặc Gộp bàn.',
    'move.order_not_found' =>
      'Một đơn đã đổi hoặc không còn ở bàn này. Tải lại rồi chọn lại.',
    'table.target_occupied' =>
      'Bàn nhận vừa có khách hoặc không nhận đơn. Chọn bàn khác.',
    'table.move_key_conflict' =>
      'Yêu cầu này khác với lần gửi trước. Đóng hộp thoại rồi mở lại.',
    _ => DesktopTableMergeController.reasonText(code),
  };

  String _reason(MainBackendException e) {
    final code = e.errorCode;
    if (code != null && code.isNotEmpty) return reasonText(code);
    return switch (e.statusCode) {
      403 => 'Tài khoản không đủ quyền chuyển đơn.',
      409 => 'Bàn đã thay đổi. Tải lại rồi chọn lại.',
      404 || 503 =>
        'Hệ thống chưa có hoặc chưa bật chuyển đơn sang bàn khác (hệ thống chưa cập nhật). Chưa có gì bị thay đổi.',
      _ => 'Chưa chuyển được đơn. Thử lại sau ít giây.',
    };
  }

  static const _noAnswer =
      'Chưa biết kết quả chuyển đơn. Bấm Chuyển lại: hệ thống không chuyển hai lần.';

  Future<void> load(String sessionId) async {
    busy = true;
    problem = null;
    _notify();
    try {
      await cashier.loadTables();
      if (!cashier.sessions.any((s) => s.id == sessionId)) {
        problem = 'Phiên bàn đã thay đổi. Tải lại sơ đồ bàn trước khi chuyển.';
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Other tables with guests.
  List<MainTableSession> sessionTargets(String sessionId) => [
    for (final s in cashier.sessions)
      if (s.id != sessionId) s,
  ];

  /// Free tables of the same branch that can take orders.
  List<MainDiningTable> freeTargets(MainDiningTable source) => [
    for (final t in cashier.tables)
      if (t.id != source.id &&
          t.branchId == source.branchId &&
          t.status == 'Available' &&
          cashier.sessionOf(t) == null)
        t,
  ];

  void toggle(String orderId) {
    if (busy) return;
    if (!selected.remove(orderId)) selected.add(orderId);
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
    final ids = selected.toList()..sort();
    return '$source|${ids.join(',')}|${targetSession?.id ?? freeTarget?.id}';
  }

  /// True when the Backend saved the move (also while the Bar has not been told yet).
  Future<bool> move(MainTableSession source) async {
    if (busy || !ready) return false;
    final pair = _pair(source.id);
    final key = _keys.putIfAbsent(pair, newRequestId);
    final ids = selected.toList()..sort();
    busy = true;
    problem = null;
    _notify();
    try {
      final answer = await cashier.operations.moveOrders(
        source: source,
        orderIds: ids,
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
      // A refusal means nothing moved: the next try is a new request. Anything else may have been saved: keep the key.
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
