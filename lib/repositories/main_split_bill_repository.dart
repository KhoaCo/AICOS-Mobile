import 'dart:convert';
import '../utils/request_id.dart';
import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../services/main_backend_client.dart';
import 'main_identity_repository.dart';

class MainSplitBillRepository {
  MainSplitBillRepository(
    this.identity,
    this.billId,
    this.sessionId,
    this.branchId,
  );
  final MainIdentityRepository identity;
  final String billId, sessionId, branchId;
  JsonObject? plan;
  JsonObject? _pending;
  String? _key, _actor;
  bool sending = false;
  bool get uncertain => _pending != null;
  String get _path => '/api/v1/payments/bills/$billId/split-plan';
  void _authorize() {
    if (identity.user?.canOperateCounter != true ||
        identity.user?.branchId != null &&
            identity.user?.branchId != branchId) {
      throw const AuthenticationException(
        'Tài khoản chưa có quyền quản lý nhóm thanh toán.',
      );
    }
  }

  JsonObject _read(Object? value) {
    final row = jsonObject(value);
    if (row['billId'] != billId ||
        row['sessionId'] != sessionId ||
        row['branchId'] != branchId) {
      throw const FormatException('Phân bổ không khớp Bill/phiên/chi nhánh.');
    }
    wholeVnd(row['rootTotal']);
    wholeVnd(row['allocatedSubtotal']);
    wholeVnd(row['unallocatedSubtotal']);
    return row;
  }

  Future<JsonObject> refresh() async {
    _authorize();
    plan = null;
    return plan = _read(
      await identity.request(
        'GET',
        '$_path?sessionId=${Uri.encodeQueryComponent(sessionId)}',
      ),
    );
  }

  Future<JsonObject> save(List<JsonObject> groups) {
    _authorize();
    if (plan == null ||
        sending ||
        uncertain ||
        plan!['editable'] != true ||
        identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Tải lại hoặc xác minh yêu cầu cũ trước khi lưu.',
      );
    }
    _pending =
        jsonDecode(
              jsonEncode({
                'sessionId': sessionId,
                'version': plan!['version'],
                'fingerprint': plan!['fingerprint'],
                'groups': groups,
              }),
            )
            as JsonObject;
    _key = newId();
    _actor = identity.user!.id;
    return retry();
  }

  Future<JsonObject> retry() async {
    _authorize();
    if (_pending == null ||
        sending ||
        _actor != identity.user!.id ||
        identity.user!.mustChangePassword) {
      throw const AuthenticationException(
        'Yêu cầu không thuộc tài khoản hiện tại.',
      );
    }
    sending = true;
    plan = null;
    try {
      _read(
        await identity.request(
          'PUT',
          _path,
          body: _pending,
          headers: {'Idempotency-Key': _key!},
        ),
      );
      _pending = null;
      // A replay receipt can predate another cashier's edit or Bill lock.
      return await refresh();
    } on MainBackendException catch (e) {
      if ({400, 403, 404, 409, 422}.contains(e.statusCode)) _pending = null;
      rethrow;
    } finally {
      sending = false;
    }
  }

  Future<List<JsonObject>> history() async {
    _authorize();
    return jsonObjects(
      await identity.request(
        'GET',
        '$_path/history?sessionId=${Uri.encodeQueryComponent(sessionId)}',
      ),
    );
  }

  static String newId() {
    return newRequestId();
  }
}
