import 'package:flutter/foundation.dart' show protected;

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/session_discount.dart';
import '../services/main_backend_client.dart';
import '../utils/request_id.dart';
import 'main_operations_repository.dart';

class MainSessionDiscountRepository {
  MainSessionDiscountRepository(this.operations, this.sessionId, this.branchId);
  final MainOperationsRepository operations;
  final String sessionId, branchId;
  SessionDiscount? view;
  JsonObject? _pending;
  String? _key, _actor;
  bool sending = false;
  bool get uncertain => _pending != null;

  /// Where the discount lives on the Backend. A takeaway or counter order has its own (see `MainOrderDiscountRepository`).
  @protected
  String get path => '/api/v1/orders/qr/sessions/$sessionId/manual-discount';

  void _authorize() {
    final user = operations.identity.user;
    if (user?.canOperateCounter != true ||
        user?.mustChangePassword != false ||
        user?.branchId != null && user?.branchId != branchId ||
        uncertain && _actor != user?.id) {
      throw const AuthenticationException(
        'Chỉ thu ngân hoặc quản lý đã đổi mật khẩu được điều chỉnh giảm giá.',
      );
    }
  }

  @protected
  SessionDiscount parse(Object? value) {
    final result = SessionDiscount.fromJson(jsonObject(value));
    if (result.sessionId != sessionId || result.branchId != branchId) {
      throw const FormatException('Giảm giá không khớp phiên hoặc chi nhánh.');
    }
    return result;
  }

  Future<SessionDiscount> refresh() async {
    _authorize();
    view = null;
    return view = parse(await operations.identity.request('GET', path));
  }

  Future<SessionDiscount> save(String mode, num value, String reason) {
    _authorize();
    if (sending || uncertain || view?.canEdit != true) {
      throw const AuthenticationException(
        'Tải lại hoặc xác minh yêu cầu cũ trước.',
      );
    }
    final validValue =
        value.isFinite &&
        value >= 0 &&
        (mode == 'AMOUNT' && value == value.round() && value < view!.subtotal ||
            mode == 'PERCENT' &&
                value < 100 &&
                (value * 100 - (value * 100).round()).abs() < .000001);
    final text = reason.trim();
    if (!validValue || text.length < 5 || text.length > 250) {
      throw const AuthenticationException(
        'Nhập số tiền/phần trăm và lý do hợp lệ.',
      );
    }
    _pending = {
      'expectedFingerprint': view!.fingerprint,
      'expectedRevision': view!.revision,
      'mode': mode,
      'value': value,
      'reason': text,
    };
    _key = newRequestId();
    _actor = operations.identity.user!.id;
    return retry();
  }

  Future<SessionDiscount> retry() async {
    _authorize();
    if (sending || !uncertain || _actor != operations.identity.user!.id) {
      throw const AuthenticationException(
        'Yêu cầu không thuộc tài khoản hiện tại.',
      );
    }
    sending = true;
    try {
      final result = parse(
        await operations.identity.request(
          'PUT',
          path,
          body: _pending,
          headers: {'Idempotency-Key': _key!},
        ),
      );
      if (result.operationId == null ||
          result.revision != (_pending!['expectedRevision'] as int) + 1 ||
          result.mode != _pending!['mode'] ||
          result.value != _pending!['value']) {
        throw const FormatException('Chưa xác minh được biên nhận điều chỉnh.');
      }
      _pending = null;
      // A replay proves a past commit; reload before displaying it as current state.
      return await refresh();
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
