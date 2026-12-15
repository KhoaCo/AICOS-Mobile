import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/pending_table_transfer.dart';
import '../services/main_backend_client.dart';
import 'main_identity_repository.dart';
import '../utils/request_id.dart';

/// Pending moves retain one actor/key/body; a partial synchronization is not success.
class MainTableTransferRepository {
  MainTableTransferRepository(this.identity);
  final MainIdentityRepository identity;
  final Map<
    String,
    ({
      String actor,
      String key,
      MainDiningTable source,
      MainDiningTable target,
      JsonObject body,
    })
  >
  _pending = {};
  final Set<String> _sending = {};
  final Map<String, String> _operationIds = {};
  bool _validHistory(JsonObject row) =>
      [
        'id',
        'sessionId',
        'branchId',
        'sourceTableId',
        'tableId',
        'tableCode',
      ].every(
        (key) => row[key] is String && (row[key] as String).trim().isNotEmpty,
      ) &&
      {'COMPLETED', 'PENDING_SYNC'}.contains(row['syncStatus']);
  PendingTableTransfer? pendingForTable(String tableId) {
    if (identity.user?.canOperateCounter != true ||
        identity.user?.mustChangePassword != false) {
      return null;
    }
    for (final entry in _pending.entries) {
      final request = entry.value;
      if (request.actor == identity.user!.id &&
          (identity.user!.branchId == null ||
              identity.user!.branchId == request.source.branchId) &&
          (request.source.id == tableId || request.target.id == tableId)) {
        return PendingTableTransfer(
          sessionId: entry.key,
          source: request.source,
          target: request.target,
          operationId: _operationIds[entry.key],
        );
      }
    }
    return null;
  }

  Future<JsonObject> resume(PendingTableTransfer pending) async {
    _authorize();
    final request = _pending[pending.sessionId];
    if (request == null ||
        request.actor != identity.user!.id ||
        request.source.id != pending.source.id ||
        request.target.id != pending.target.id) {
      throw const AuthenticationException(
        'Không có yêu cầu chuyển bàn cũ của tài khoản này.',
      );
    }
    _authorize(request.source.branchId);
    final operation = _operationIds[pending.sessionId];
    // A received operation is checked using GET; a lost ACK replays the exact key/body.
    if (operation == null) {
      return move(pending.sessionId, request.source, request.target);
    }
    if (!_sending.add(pending.sessionId)) {
      throw const AuthenticationException('Đang kiểm tra chuyển bàn.');
    }
    try {
      return await status(operation);
    } finally {
      _sending.remove(pending.sessionId);
    }
  }

  void _authorize([String? branchId]) {
    if (identity.user?.canOperateCounter != true ||
        identity.user?.mustChangePassword != false ||
        branchId != null &&
            identity.user?.branchId != null &&
            identity.user?.branchId != branchId) {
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
    _authorize(source.branchId);
    if (_sending.contains(session)) {
      throw const AuthenticationException('Đang kiểm tra chuyển bàn.');
    }
    _sending.add(session);
    final old = _pending[session];
    try {
      final actor = identity.user!.id;
      if (old != null &&
          (old.actor != identity.user!.id ||
              old.source.id != source.id ||
              old.target.id != target.id)) {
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
          'Hệ thống chưa bật chuyển bàn có xác minh đồng bộ.',
        );
      }
      final request =
          old ??
          (
            actor: identity.user!.id,
            key: newRequestId(),
            source: source,
            target: target,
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
      if (identity.user?.id != actor) {
        throw const AuthenticationException(
          'Tài khoản đã thay đổi. Chưa xác minh kết quả chuyển bàn.',
        );
      }
      if (row['sessionId'] != session ||
          row['tableId'] != target.id ||
          row['tableCode'] != target.code ||
          row['operationId'] is! String ||
          (row['operationId'] as String).isEmpty ||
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
      if (old == null && {400, 403, 404, 409, 422}.contains(e.statusCode)) {
        _pending.remove(session);
        _operationIds.remove(session);
      }
      rethrow;
    } finally {
      _sending.remove(session);
    }
  }

  Future<List<JsonObject>> historyForTable(MainDiningTable table) async {
    _authorize(table.branchId);
    final actor = identity.user!.id;
    final path = Uri(
      path: '/api/v1/orders/qr/transfers',
      queryParameters: {'branchId': table.branchId, 'tableId': table.id},
    );
    final rows = jsonObjects(await identity.request('GET', path.toString()));
    if (identity.user?.id != actor) {
      throw const AuthenticationException('Tài khoản đã thay đổi.');
    }
    for (final row in rows) {
      if (!_validHistory(row) ||
          row['branchId'] != table.branchId ||
          row['sourceTableId'] != table.id && row['tableId'] != table.id) {
        throw const FormatException(
          'Lịch sử chuyển bàn không khớp chi nhánh hoặc bàn.',
        );
      }
    }
    return rows;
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
    final actor = identity.user!.id;
    final row = jsonObject(
      await identity.request('GET', '/api/v1/orders/qr/transfers/$operation'),
    );
    if (identity.user?.id != actor ||
        row['id'] != operation ||
        !_validHistory(row)) {
      throw const FormatException('Lịch sử chuyển bàn không khớp.');
    }
    final session = row['sessionId'] as String?;
    _authorize(row['branchId'] as String?);
    final trackedSession = _operationIds.entries
        .where((e) => e.value == operation)
        .firstOrNull
        ?.key;
    final request = _pending[trackedSession];
    if (request != null &&
        (session != trackedSession ||
            request.actor != actor ||
            row['branchId'] != request.source.branchId ||
            row['sourceTableId'] != request.source.id ||
            row['tableId'] != request.target.id ||
            row['tableCode'] != request.target.code)) {
      throw const FormatException('Kết quả không khớp yêu cầu chuyển bàn cũ.');
    }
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
