import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/table_merge.dart';
import '../services/main_backend_client.dart';
import '../utils/request_id.dart';
import 'desktop_cashier_controller.dart';

/// "Gộp bàn": every unpaid order of another table moves to this table, the other session closes and its table is free again.
/// One bill for both tables. The Backend refuses it once a bill is collecting or paid, so this never splits money.
class DesktopTableMergeController extends ChangeNotifier {
  DesktopTableMergeController(this.cashier);
  final DesktopCashierController cashier;

  bool busy = false;

  /// The Backend answered that table merging is not turned on.
  bool unavailable = false;
  String? problem;

  /// The table picked to be poured into this one, and what the Backend says about it.
  MainTableSession? source;
  MergeCheck? check;

  /// The answer of a merge that went through (shown once by the screen).
  MergeResult? result;
  bool _disposed = false;

  /// One key per (staying table, merged table): a lost answer is retried with the same key and never merges twice.
  final Map<String, String> _keys = {};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// What a stable reason code means for the cashier.
  static String reasonText(String code) => switch (code) {
    'billing.session_frozen' =>
      'Một trong hai bàn đã chốt thu hoặc đã thanh toán, không gộp được.',
    'order.cancel_pending' =>
      'Còn yêu cầu hủy món đang chờ pha chế. Chờ xong rồi gộp.',
    'table.transfer_pending' =>
      'Còn một lần chuyển hoặc gộp bàn chưa báo xong sang pha chế. Chờ vài giây rồi thử lại.',
    'table.transfer_paid' =>
      'Bàn được gộp có đơn đã thanh toán hoặc đã hoàn tất, không gộp được.',
    'order.cup_serving_required' =>
      'Bàn có đơn phục vụ theo từng ly, không gộp được.',
    'merge.source_discount' =>
      'Bàn được gộp đang có giảm giá. Gỡ giảm giá của bàn đó trước khi gộp.',
    'merge.same_table' => 'Chọn một bàn khác.',
    'merge.different_branch' => 'Hai bàn thuộc hai chi nhánh khác nhau.',
    'qr.session_closed' =>
      'Một trong hai bàn đã đóng phiên. Tải lại rồi chọn lại.',
    'table.merge_stale' => 'Bàn đã thay đổi. Tải lại rồi chọn lại.',
    'table.merge_key_conflict' =>
      'Yêu cầu gộp này khác với lần gửi trước. Đóng hộp thoại rồi mở lại.',
    _ => 'Hai bàn này chưa gộp được.',
  };

  static const _noAnswer =
      'Chưa biết kết quả gộp bàn. Bấm Gộp lại: hệ thống không gộp hai lần.';

  String _reason(MainBackendException e) {
    final code = e.errorCode;
    if (code != null && code.isNotEmpty) return reasonText(code);
    return switch (e.statusCode) {
      403 => 'Tài khoản không đủ quyền gộp bàn.',
      409 => 'Bàn đã thay đổi. Tải lại rồi chọn lại.',
      503 => 'Hệ thống chưa bật gộp bàn.',
      _ => 'Chưa gộp được bàn. Thử lại sau ít giây.',
    };
  }

  /// Reads the tables and sessions again.
  Future<void> load(String sessionId) async {
    busy = true;
    problem = null;
    _notify();
    try {
      await cashier.loadTables();
      if (!cashier.sessions.any((s) => s.id == sessionId)) {
        problem = 'Phiên bàn đã thay đổi. Tải lại sơ đồ bàn trước khi gộp.';
      }
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Other tables with guests: the ones that can be poured into this one.
  List<MainTableSession> candidates(String sessionId) => [
    for (final s in cashier.sessions)
      if (s.id != sessionId) s,
  ];

  Future<void> choose(MainTableSession target, MainTableSession picked) async {
    if (busy) return;
    source = picked;
    check = null;
    problem = null;
    busy = true;
    _notify();
    try {
      final answer = await cashier.operations.mergeCheck(target.id, picked.id);
      if (source?.id != picked.id) return;
      unavailable = answer == null;
      check = answer;
    } on SessionExpiredException {
      cashier.onExpired?.call();
    } on MainBackendException catch (e) {
      problem = _reason(e);
    } on AuthenticationException catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'Chưa kiểm tra được hai bàn. Thử lại sau ít giây.';
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Merges [source] into [target]. True when the Backend saved it (also when the Bar has not been told yet).
  Future<bool> merge(MainTableSession target) async {
    final picked = source;
    if (busy || picked == null || check?.eligible != true) return false;
    final pair = '${target.id}>${picked.id}';
    final key = _keys.putIfAbsent(pair, newRequestId);
    busy = true;
    problem = null;
    _notify();
    try {
      final answer = await cashier.operations.mergeTables(
        target: target,
        source: picked,
        key: key,
      );
      _keys.remove(pair);
      result = answer;
      // The bill of this table now holds every order: read the floor and the bill again.
      busy = false;
      await cashier.loadTables();
      return true;
    } on SessionExpiredException {
      cashier.onExpired?.call();
    } on MainBackendException catch (e) {
      // A refusal means nothing was merged: the next try is a new request. Anything else may have been saved: keep the key.
      final refused = {400, 403, 404, 409, 422, 503}.contains(e.statusCode);
      if (refused) {
        _keys.remove(pair);
        check = null;
      }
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
