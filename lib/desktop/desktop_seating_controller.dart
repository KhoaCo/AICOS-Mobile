import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/seating_link.dart';
import '../services/main_backend_client.dart';
import 'desktop_cashier_controller.dart';

/// "Ghép bàn": tables seated together get a shared label on the Backend and keep their own orders, bill and payment. Nothing moves between
/// sessions; one bill for several tables is "Gộp bàn" (DesktopTableMergeController). Uses the same calls as the phone.
class DesktopSeatingController extends ChangeNotifier {
  DesktopSeatingController(this.cashier);
  final DesktopCashierController cashier;

  bool busy = false;

  /// The group of the session read last; null before the read or while the Backend has the feature off.
  SeatingLink? link;

  /// The Backend answered that seating links are not turned on.
  bool unavailable = false;
  String? problem;

  /// What the last finished change says (shown once by the screen).
  String? notice;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String _reason(MainBackendException e) => switch (e.statusCode) {
    403 => 'Tài khoản không đủ quyền ghép bàn.',
    409 =>
      'Phiên đã thay đổi (có thể một bàn vừa đóng hoặc đã được ghép). Tải lại rồi chọn lại.',
    503 => 'Hệ thống chưa bật ghép bàn.',
    _ => 'Chưa ghép được bàn. Thử lại sau ít giây.',
  };

  Future<T?> _run<T>(Future<T> Function() action) async {
    if (busy) return null;
    busy = true;
    problem = null;
    _notify();
    try {
      return await action();
    } on SessionExpiredException {
      cashier.onExpired?.call();
    } on MainBackendException catch (e) {
      problem = _reason(e);
    } on AuthenticationException catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'Chưa đọc được trạng thái ghép bàn. Thử lại sau ít giây.';
    } finally {
      busy = false;
      _notify();
    }
    return null;
  }

  /// Reads the tables, the sessions and the group of [sessionId] again.
  Future<void> load(String sessionId) async {
    notice = null;
    await _run(() async {
      await cashier.loadTables();
      if (!cashier.sessions.any((s) => s.id == sessionId)) {
        problem = 'Phiên bàn đã thay đổi. Tải lại sơ đồ bàn trước khi ghép.';
        return;
      }
      link = await cashier.operations.seatingLink(sessionId);
      unavailable = link == null;
    });
  }

  /// Open tables that can still join: not this one and not already in its group.
  List<MainTableSession> candidates(String sessionId) {
    final inGroup = {
      for (final m in link?.members ?? <SeatingMember>[]) m.sessionId,
    };
    return [
      for (final s in cashier.sessions)
        if (s.id != sessionId && !inGroup.contains(s.id)) s,
    ];
  }

  Future<bool> join(String sessionId, MainTableSession target) async {
    final fresh = cashier.sessions.any((s) => s.id == target.id);
    if (!fresh) {
      problem = 'Bàn ${target.tableCode} vừa đóng phiên. Chọn bàn khác.';
      _notify();
      return false;
    }
    final result = await _run(
      () => cashier.operations.linkSeating(sessionId, target.id),
    );
    if (result == null) return false;
    link = result;
    notice =
        'Đã ghép: ${result.members.map((m) => m.tableCode).join(' + ')}. Mỗi bàn vẫn thanh toán riêng.';
    _notify();
    return true;
  }

  Future<bool> leave(String sessionId, String tableCode) async {
    final result = await _run(
      () => cashier.operations.unlinkSeating(sessionId),
    );
    if (result == null) return false;
    link = result;
    notice = 'Đã gỡ ghép bàn $tableCode.';
    _notify();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
