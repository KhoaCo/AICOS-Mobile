import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/order_cancellation.dart';
import '../services/main_backend_client.dart';
import '../utils/request_id.dart';
import 'main_operations_repository.dart';

class MainOrderCancellationRepository {
  MainOrderCancellationRepository(
    this.operations,
    this.orderId,
    this.sessionId,
    this.branchId,
  );
  final MainOperationsRepository operations;
  final String orderId, sessionId, branchId;
  OrderCancellationView? view;
  JsonObject? _pending;
  String? _key, _actor;
  OrderCancellationOperation? _acknowledged;
  bool sending = false;
  bool get uncertain => _pending != null;
  bool get canRetry => uncertain || _acknowledged?.active == true;
  String get _path => '/api/v1/orders/$orderId/cancellation';

  void _authorize() {
    final user = operations.identity.user;
    if (user?.canOperateCounter != true ||
        user?.mustChangePassword != false ||
        user?.branchId != null && user?.branchId != branchId ||
        _actor != null && _actor != user?.id) {
      throw const AuthenticationException(
        'Thu ngân hoặc quản lý đã đổi mật khẩu mới được yêu cầu hủy.',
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
    final result = OrderCancellationView.fromJson(
      jsonObject(await operations.identity.request('GET', _path)),
    );
    _scope(result.orderId, result.sessionId, result.branchId);
    if (result.operation case final op?) {
      _scope(op.orderId, op.sessionId, op.branchId);
    }
    _checkReceipt(result.operation);
    // GET cannot correlate an unknown POST to its idempotency key.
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

  Future<void> cancel(String reason) {
    _authorize();
    final text = reason.trim();
    if (sending ||
        uncertain ||
        view?.canRequest != true ||
        text.length < 5 ||
        text.length > 250) {
      throw const AuthenticationException(
        'Tải lại điều kiện hủy và nhập lý do từ 5–250 ký tự.',
      );
    }
    _pending = {
      'expectedSessionId': sessionId,
      'expectedFingerprint': view!.fingerprint,
      'reason': text,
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
      final response = await operations.identity.request(
        'POST',
        uncertain ? _path : '$_path/${operation!.id}/retry',
        body: _pending,
        headers: uncertain ? {'Idempotency-Key': _key!} : const {},
      );
      final op = OrderCancellationOperation.fromJson(jsonObject(response));
      _scope(op.orderId, op.sessionId, op.branchId);
      if (!uncertain && op.id != operation!.id ||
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
