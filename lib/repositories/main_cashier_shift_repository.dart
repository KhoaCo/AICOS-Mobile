import 'dart:math';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../services/main_backend_client.dart';
import 'main_identity_repository.dart';
import 'main_order_actor_repository.dart';

/// Money shifts only; never uses attendance or payroll endpoints.
class MainCashierShiftRepository {
  MainCashierShiftRepository(this.identity, this.branchId);
  final MainIdentityRepository identity;
  final String branchId;
  String? _path, _key, _actor;
  JsonObject? _body;
  bool sending = false;
  bool get uncertain => _path != null;
  void _authorizeRead() {
    if (identity.user?.canOperateCounter != true) {
      throw const AuthenticationException('Tài khoản chưa có quyền thu ngân.');
    }
  }

  void _authorizeWrite() {
    _authorizeRead();
    if (identity.user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Tài khoản đang dùng mật khẩu do quản trị cấp. Đổi mật khẩu trước khi mở/kết ca hoặc thu tiền.',
      );
    }
  }

  Future<List<JsonObject>> shifts({String? status, DateTime? from}) async {
    _authorizeRead();
    final rows = jsonObjects(
      await identity.request(
        'GET',
        '/api/v1/payments/cashier-shifts?branchId=${Uri.encodeQueryComponent(branchId)}${status == null ? '' : '&status=$status'}${from == null ? '' : '&from=${Uri.encodeQueryComponent(from.toUtc().toIso8601String())}'}',
      ),
    );
    for (final row in rows) {
      _scope(row);
    }
    final names = await MainOrderActorRepository(
      identity,
    ).names(rows.map((r) => r['cashierId']).whereType<String>());
    for (final row in rows) {
      row['cashierName'] = names[row['cashierId']];
    }
    return rows;
  }

  void _scope(JsonObject row) {
    if (row['branchId'] != branchId) {
      throw const FormatException('Ca không thuộc chi nhánh đang xem.');
    }
  }

  Future<JsonObject> detail(String id) async {
    _authorizeRead();
    final row = jsonObject(
      await identity.request('GET', '/api/v1/payments/cashier-shifts/$id'),
    );
    _scope(row);
    if (row['id'] != id) {
      throw const FormatException('Ca không khớp.');
    }
    row['cashierName'] = (await MainOrderActorRepository(
      identity,
    ).names([row['cashierId'] as String]))[row['cashierId']];
    return row;
  }

  Future<List<JsonObject>> transactions(String id) async {
    await detail(id);
    final rows = jsonObjects(
      await identity.request(
        'GET',
        '/api/v1/payments/cashier-shifts/$id/transactions',
      ),
    );
    for (final row in rows) {
      _scope(row);
      if (row['shiftId'] != id) {
        throw const FormatException('Giao dịch không thuộc ca đang xem.');
      }
    }
    final names = await MainOrderActorRepository(
      identity,
    ).names(rows.map((r) => r['cashierId']).whereType<String>());
    for (final row in rows) {
      row['cashierName'] = names[row['cashierId']];
    }
    return rows;
  }

  Future<JsonObject> collections() async {
    _authorizeRead();
    final row = jsonObject(
      await identity.request(
        'GET',
        '/api/v1/reporting/collections?branchId=${Uri.encodeQueryComponent(branchId)}',
      ),
    );
    _scope(row);
    return row;
  }

  Future<JsonObject> open(int cash, String note) => _start(
    '/api/v1/payments/cashier-shifts',
    {'branchId': branchId, 'openingCash': cash, 'note': note},
  );
  Future<JsonObject> close(JsonObject shift, int cash, String note) => _start(
    '/api/v1/payments/cashier-shifts/${shift['id']}/close',
    {'version': shift['version'], 'countedCash': cash, 'note': note},
  );
  Future<JsonObject> _start(String path, JsonObject body) {
    _authorizeWrite();
    if (uncertain || sending) {
      throw const AuthenticationException(
        'Kiểm tra yêu cầu cũ trước khi tạo yêu cầu mới.',
      );
    }
    _path = path;
    _body = body;
    _actor = identity.user!.id;
    _key = List.generate(
      24,
      (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return retry();
  }

  Future<JsonObject> retry() async {
    _authorizeWrite();
    if (sending || _path == null || identity.user!.id != _actor) {
      throw const AuthenticationException(
        'Yêu cầu ca không thuộc tài khoản hiện tại.',
      );
    }
    sending = true;
    try {
      final row = jsonObject(
        await identity.request(
          'POST',
          _path!,
          body: _body,
          headers: {'Idempotency-Key': _key!},
        ),
      );
      _scope(row);
      _path = null;
      _body = null;
      return row;
    } on MainBackendException catch (error) {
      if ({400, 403, 404, 409, 422}.contains(error.statusCode)) {
        _path = null;
        _body = null;
      }
      rethrow;
    } finally {
      sending = false;
    }
  }
}
