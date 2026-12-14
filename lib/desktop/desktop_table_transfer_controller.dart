import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/pending_table_transfer.dart';
import '../repositories/main_operations_repository.dart';
import '../services/main_backend_client.dart';
import 'desktop_cashier_controller.dart';

/// Where a table transfer stands after a try.
enum TransferStep {
  /// The session sits at the new table and the Bar has confirmed.
  done,

  /// The session moved but the Bar has not confirmed yet: only a check is possible, never a second transfer.
  syncing,

  /// No answer came, so nobody knows whether the session moved: only checking the same request is possible.
  verify,

  /// Nothing was moved (a refusal, or a check before the request left).
  failed,
}

/// One line of the transfer history of a table.
class TransferRecord {
  const TransferRecord({
    required this.id,
    required this.from,
    required this.to,
    required this.synced,
    required this.when,
    required this.actor,
    this.merged = false,
    this.kind = 'TRANSFER',
  });
  final String id, from, to, actor;
  final bool synced;

  /// The row is a table merge (one bill), not a move.
  final bool merged;

  /// TRANSFER, MERGE, MOVE_ORDERS (whole rounds moved) or MOVE_ITEMS (served cups split off).
  final String kind;
  final DateTime? when;
}

/// Moving the open session of a table to a free table of the same branch on the real Backend, with the same repository the phone uses
/// ([MainTableTransferRepository]): one request key per move, the same request sent again when no answer came, never a second one.
///
/// Everything that is not a definite answer keeps the request in that repository, so the screen can only offer to check it
/// ([verify]); a definite refusal drops it and the cashier can choose again.
class DesktopTableTransferController extends ChangeNotifier {
  DesktopTableTransferController(this.cashier);
  final DesktopCashierController cashier;

  MainOperationsRepository get _operations => cashier.operations;

  bool busy = false;

  /// Why the last try did not finish, in words for the cashier.
  String? problem;

  /// What the last finished transfer says (shown once by the screen).
  String? notice;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// A move of this table that was sent but not confirmed (this run).
  PendingTableTransfer? pendingFor(MainDiningTable table) =>
      _operations.tableTransfers.pendingForTable(table.id);

  /// Why the table cannot be moved now, or null when it can.
  String? blockedReason(MainDiningTable table) {
    if (cashier.sessionOf(table) == null) return 'Bàn chưa có phiên để chuyển.';
    if (pendingFor(table) != null) return null;
    if (cashier.sessionLocked) {
      return 'Phiên đang thu tiền hoặc đã thanh toán nên không chuyển bàn được.';
    }
    return null;
  }

  /// Free tables of the same branch: they can take orders, nobody sits there and no session is open.
  List<MainDiningTable> targetsFor(MainDiningTable source) => [
    for (final t in cashier.tables)
      if (t.id != source.id &&
          t.branchId == source.branchId &&
          t.status == 'Available' &&
          cashier.sessionOf(t) == null)
        t,
  ];

  /// Forgets what the last try said, without telling the screen (the dialog calls it while it is being built).
  void forgetMessages() {
    problem = null;
    notice = null;
  }

  static const _noAnswer =
      'Chưa nhận được phản hồi nên chưa biết phiên đã chuyển hay chưa. Kiểm tra đúng yêu cầu vừa gửi, không chuyển lại.';

  String _reason(MainBackendException e) {
    // A conflict says why in a code: tell the cashier the real reason instead of one line for all of them.
    final byCode = switch (e.errorCode) {
      'table.transfer_pending' =>
        'Lần chuyển hoặc gộp trước của bàn này chưa được báo xong sang màn hình pha chế nên chưa chuyển tiếp được. Thử lại sau ít phút; nếu vẫn vậy, báo quản lý kiểm tra kết nối pha chế.',
      'billing.session_frozen' =>
        'Bill của bàn đã chốt thu hoặc đã thanh toán, không chuyển bàn được.',
      'table.transfer_paid' =>
        'Bàn có đơn đã thanh toán hoặc đã hoàn tất, không chuyển bàn được.',
      'order.cancel_pending' =>
        'Còn yêu cầu hủy món đang chờ pha chế. Chờ xong rồi chuyển.',
      'order.cup_serving_required' =>
        'Bàn có đơn phục vụ theo từng ly, không chuyển bàn được.',
      'table.target_occupied' =>
        'Bàn đích vừa có khách hoặc không nhận đơn. Chọn bàn khác.',
      _ => null,
    };
    if (byCode != null) return byCode;
    return switch (e.statusCode) {
      403 => 'Tài khoản không đủ quyền chuyển bàn của phiên này.',
      409 =>
        'Phiên hoặc bàn đích vừa thay đổi (có thể người khác vừa dùng bàn đó). Chọn lại bàn.',
      503 => 'Hệ thống chưa bật chuyển bàn.',
      _ => _noAnswer,
    };
  }

  /// Moves the open session of [source] to [target]. The tables and the session are read again first, so a table that someone has just
  /// taken is not offered.
  Future<TransferStep> start(
    MainDiningTable source,
    MainDiningTable target,
  ) async {
    if (busy) return TransferStep.failed;
    busy = true;
    problem = null;
    notice = null;
    _notify();
    try {
      await cashier.loadTables();
      final session = cashier.sessionOf(source);
      final fresh = cashier.tables.where((t) => t.id == target.id).firstOrNull;
      if (session == null || cashier.sessionLocked) {
        problem =
            'Phiên đã thay đổi hoặc đang thu tiền. Tải lại sơ đồ bàn trước khi chuyển.';
        return TransferStep.failed;
      }
      if (fresh == null ||
          fresh.status != 'Available' ||
          cashier.sessionOf(fresh) != null) {
        problem = 'Bàn ${target.code} vừa có người dùng. Chọn bàn khác.';
        return TransferStep.failed;
      }
      final result = await _operations.transferTableSession(
        session.id,
        source,
        fresh,
      );
      if (result['syncStatus'] == 'COMPLETED') {
        await _arrived(fresh);
        return TransferStep.done;
      }
      problem =
          'Phiên đã được chuyển sang bàn ${fresh.code}, hệ thống đang báo đổi bàn sang màn hình pha chế (không ai phải bấm nhận). Kiểm tra lại sau ít giây.';
      // The session is at its new table already: the map shows it there while the Bar catches up.
      await cashier.loadTables();
      return TransferStep.syncing;
    } on SessionExpiredException {
      cashier.onExpired?.call();
      return TransferStep.failed;
    } on MainBackendException catch (e) {
      problem = _reason(e);
      return pendingFor(source) != null
          ? TransferStep.verify
          : TransferStep.failed;
    } on AuthenticationException catch (e) {
      problem = e.message;
      return TransferStep.failed;
    } catch (_) {
      problem = _noAnswer;
      return pendingFor(source) != null
          ? TransferStep.verify
          : TransferStep.failed;
    } finally {
      busy = false;
      _notify();
    }
  }

  /// Checks the request that was sent and not confirmed: the same request is sent again while no answer was received, the Backend is
  /// asked for its state once it was. Never a new transfer.
  Future<TransferStep> verify(MainDiningTable source) async {
    final pending = pendingFor(source);
    if (pending == null) return TransferStep.failed;
    if (busy) return TransferStep.verify;
    busy = true;
    problem = null;
    _notify();
    try {
      final row = await _operations.tableTransfers.resume(pending);
      if (row['sessionId'] != pending.sessionId ||
          row['tableId'] != pending.target.id) {
        problem =
            'Kết quả kiểm tra không khớp yêu cầu chuyển bàn. Tải lại sơ đồ bàn rồi đối chiếu.';
        return TransferStep.verify;
      }
      if (row['syncStatus'] == 'COMPLETED') {
        await _arrived(pending.target);
        return TransferStep.done;
      }
      problem =
          'Phiên đã được chuyển sang bàn ${pending.target.code}, màn hình pha chế chưa nhận được thông báo đổi bàn (không ai phải bấm nhận). Kiểm tra lại sau ít giây.';
      return TransferStep.syncing;
    } on SessionExpiredException {
      cashier.onExpired?.call();
      return TransferStep.verify;
    } on MainBackendException catch (e) {
      problem = _reason(e);
      return TransferStep.verify;
    } catch (_) {
      problem =
          'Chưa kiểm tra được. Không chuyển lại hay chuyển sang bàn khác.';
      return TransferStep.verify;
    } finally {
      busy = false;
      _notify();
    }
  }

  /// The session is at its new table: the tables are read again and that table is the one shown.
  Future<void> _arrived(MainDiningTable target) async {
    notice = 'Đã chuyển sang bàn ${target.code}.';
    await cashier.loadTables();
    cashier.selectTable(target.id);
  }

  /// The moves of this table (to it or away from it), newest first as the Backend lists them, with who made them.
  Future<List<TransferRecord>> history(MainDiningTable table) async {
    final rows = await _operations.tableTransfers.historyForTable(table);
    final names = await _operations.actors.names(
      rows.map((r) => r['actorId']).whereType<String>(),
    );
    return [
      for (final r in rows)
        TransferRecord(
          id: r['id'] as String,
          from: '${r['sourceCode'] ?? '?'}',
          to: r['tableCode'] as String,
          synced: r['syncStatus'] == 'COMPLETED',
          when: DateTime.tryParse('${r['createdAtUtc']}')?.toLocal(),
          actor: names[r['actorId']] ?? 'Chưa rõ nhân viên',
          merged: r['kind'] == 'MERGE',
          kind: r['kind'] is String ? r['kind'] as String : 'TRANSFER',
        ),
    ];
  }

  /// Asks the Backend whether one listed move has been confirmed by the Bar.
  Future<bool> isSynced(String operationId) async {
    final row = await _operations.tableTransfers.status(operationId);
    return row['syncStatus'] == 'COMPLETED';
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
