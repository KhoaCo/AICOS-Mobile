import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../services/main_backend_client.dart';
import 'main_identity_repository.dart';
import '../utils/request_id.dart';

/// Pending moves retain one actor/key/body; a partial synchronization is not success.
class MainTableTransferRepository {
  MainTableTransferRepository(this.identity);
  final MainIdentityRepository identity;
  final Map<
    String,
    ({String actor, String key, String source, String target, JsonObject body})
  >
  _pending = {};
  final Set<String> _sending = {};
  final Map<String, String> _operationIds = {};
  void _authorize() {
    if (identity.user?.canOperateCounter != true ||
        identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Tài khoản chưa đủ quyền chuyển bàn.',
      );
    }
  }

  Future<JsonObject> move(
    String session,
    MainDiningTable source,
    MainDiningTable target,
  ) async {
    _authorize();
    if (_sending.contains(session)) {
      throw const AuthenticationException('Đang kiểm tra chuyển bàn.');
    }
    _sending.add(session);
    try {
      final actor = identity.user!.id;
      final old = _pending[session];
      if (old != null &&
          (old.actor != identity.user!.id ||
              old.source != source.id ||
              old.target != target.id)) {
        throw const AuthenticationException(
          'Xác minh yêu cầu chuyển bàn cũ trước khi chọn bàn khác.',
        );
      }
      if (source.branchId != target.branchId ||
          source.id == target.id ||
          old == null && !target.canOrder) {
        throw const AuthenticationException('Bàn đích không phù hợp.');
      }
      final capability = jsonObject(
        await identity.request('GET', '/api/v1/orders/staff/capabilities'),
      );
      if (identity.user?.id != actor) {
        throw const AuthenticationException('Tài khoản đã thay đổi.');
      }
      if (capability['durableTableTransfer'] != true) {
        throw const AuthenticationException(
          'Backend chưa bật chuyển bàn có xác minh đồng bộ.',
        );
      }
      final request =
          old ??
          (
            actor: identity.user!.id,
            key: newRequestId(),
            source: source.id,
            target: target.id,
            body: <String, dynamic>{
              'expectedTableId': source.id,
              'targetQrToken': target.qrToken,
            },
          );
      _pending[session] = request;
      final row = jsonObject(
        await identity.request(
          'POST',
          '/api/v1/orders/qr/sessions/$session/transfer',
          body: request.body,
          headers: {'Idempotency-Key': request.key},
        ),
      );
      if (row['sessionId'] != session ||
          row['tableId'] != target.id ||
          row['tableCode'] != target.code ||
          row['operationId'] is! String ||
          !{'COMPLETED', 'PENDING_SYNC'}.contains(row['syncStatus'])) {
        throw const FormatException('Kết quả chuyển bàn chưa khớp yêu cầu.');
      }
      _operationIds[session] = row['operationId'] as String;
      if (row['syncStatus'] == 'COMPLETED') {
        _pending.remove(session);
        _operationIds.remove(session);
      }
      return row;
    } on MainBackendException catch (e) {
      if ({400, 403, 404, 409, 422}.contains(e.statusCode)) {
        _pending.remove(session);
        _operationIds.remove(session);
      }
      rethrow;
    } finally {
      _sending.remove(session);
    }
  }

  Future<List<JsonObject>> history(String session) async {
    _authorize();
    return jsonObjects(
      await identity.request(
        'GET',
        '/api/v1/orders/qr/sessions/$session/transfers',
      ),
    );
  }

  Future<JsonObject> status(String operation) async {
    _authorize();
    final row = jsonObject(
      await identity.request('GET', '/api/v1/orders/qr/transfers/$operation'),
    );
    if (row['id'] != operation) {
      throw const FormatException('Lịch sử chuyển bàn không khớp.');
    }
    final session = row['sessionId'] as String?;
    if (row['syncStatus'] == 'COMPLETED' &&
        session != null &&
        _operationIds[session] == operation &&
        _pending[session]?.actor == identity.user?.id) {
      _pending.remove(session);
      _operationIds.remove(session);
    }
    return row;
  }
}
