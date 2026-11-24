import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/order_cancellation.dart';
import '../models/order_line_cancellation.dart';
import '../services/main_backend_client.dart';
import '../utils/request_id.dart';
import 'main_operations_repository.dart';

/// Cancels part of an order (a line, or some units of a line) before the Bar accepts it.
/// Backend owns every rule; this class only keeps the request key and receipt so a lost answer is
/// re-checked against the same operation instead of being sent again as a new request.
class MainOrderLineCancellationRepository {
  MainOrderLineCancellationRepository(
    this.operations,
    this.orderId,
    this.sessionId,
    this.branchId,
  );
  final MainOperationsRepository operations;
  final String orderId, sessionId, branchId;
  LineCancellationView? view;
  JsonObject? _pending;
  String? _key, _actor;
  OrderCancellationOperation? _acknowledged;
  bool sending = false;
  bool get uncertain => _pending != null;
  bool get canRetry => uncertain || _acknowledged?.active == true;
  String get _path => '/api/v1/orders/$orderId/line-cancellation';

  void _authorize() {
    final user = operations.identity.user;
    if (user?.canOperateCounter != true ||
        user?.mustChangePassword != false ||
        user?.branchId != null && user?.branchId != branchId ||
        _actor != null && _actor != user?.id) {
      throw const AuthenticationException(
        'Thu ngân hoặc quản lý đã đổi mật khẩu mới được hủy bớt món.',
      );
    }
  }

  void _scope(String order, String? session, String branch) {
    if (order != orderId || session != sessionId || branch != branchId) {
      throw const FormatException(
        'Kết quả hủy không khớp đơn, phiên hoặc chi nhánh.',
      );
    }
  }

  Future<void> refresh() async {
    _authorize();
    view = null;
    final result = LineCancellationView.fromJson(
      jsonObject(await operations.identity.request('GET', _path)),
    );
    _scope(result.orderId, result.sessionId, result.branchId);
    if (result.operation case final op?) {
      _scope(op.orderId, op.sessionId, op.branchId);
    }
    _checkReceipt(result.operation);
    _acknowledged = result.operation;
    view = result;
  }

  void _checkReceipt(OrderCancellationOperation? next) {
    final previous = _acknowledged;
    if (previous == null) return;
    if (previous.active && next?.id != previous.id ||
        next?.id == previous.id &&
            (next!.version < previous.version ||
                !previous.active && next.state != previous.state)) {
      throw const FormatException('Trạng thái hủy chưa khớp yêu cầu đã nhận.');
    }
  }

  /// `lines` maps an item id to the number of units to cancel (1 up to the whole line).
  Future<void> cancel(Map<String, int> lines, String reason) {
    _authorize();
    final text = reason.trim();
    final current = view;
    if (sending ||
        uncertain ||
        current?.canRequest != true ||
        text.length < 5 ||
        text.length > 250) {
      throw const AuthenticationException(
        'Tải lại điều kiện hủy và nhập lý do từ 5–250 ký tự.',
      );
    }
    final chosen = {
      for (final e in lines.entries)
        if (e.value > 0) e.key: e.value,
    };
    if (chosen.isEmpty) {
      throw const AuthenticationException('Chọn ít nhất một món để hủy bớt.');
    }
    var cancelled = 0;
    for (final entry in chosen.entries) {
      final item = current!.items.where((i) => i.id == entry.key).firstOrNull;
      if (item == null || entry.value > item.quantity) {
        throw const AuthenticationException(
          'Số lượng hủy vượt quá số món còn lại. Tải lại đơn.',
        );
      }
      cancelled += entry.value;
    }
    if (cancelled >= current!.totalQuantity) {
      throw const AuthenticationException(
        'Hủy tất cả món thì dùng "Hủy cả đơn".',
      );
    }
    _pending = {
      'expectedSessionId': sessionId,
      'expectedFingerprint': current.fingerprint,
      'reason': text,
      'lines': [
        for (final e in chosen.entries) {'itemId': e.key, 'quantity': e.value},
      ],
    };
    _key = newRequestId();
    _actor = operations.identity.user!.id;
    return retry();
  }

  Future<void> retry() async {
    _authorize();
    if (sending || !canRetry) {
      throw const AuthenticationException(
        'Không có yêu cầu đang chờ để kiểm tra lại.',
      );
    }
    sending = true;
    final operation = _acknowledged;
    view = null;
    try {
      // Recovery of an existing operation of either scope uses the cancellation retry route.
      final response = await operations.identity.request(
        'POST',
        uncertain
            ? _path
            : '/api/v1/orders/$orderId/cancellation/${operation!.id}/retry',
        body: _pending,
        headers: uncertain ? {'Idempotency-Key': _key!} : const {},
      );
      final op = OrderCancellationOperation.fromJson(jsonObject(response));
      _scope(op.orderId, op.sessionId, op.branchId);
      if (!op.reducesLines ||
          !uncertain && op.id != operation!.id ||
          uncertain && op.reason != _pending!['reason']) {
        throw const FormatException('Sai yêu cầu hủy.');
      }
      _checkReceipt(op);
      _acknowledged = op;
      _pending = null;
      await refresh();
    } on MainBackendException catch (error) {
      if ({400, 403, 404, 409, 422}.contains(error.statusCode)) _pending = null;
      view = null;
      rethrow;
    } catch (_) {
      view = null;
      rethrow;
    } finally {
      sending = false;
    }
  }
}
