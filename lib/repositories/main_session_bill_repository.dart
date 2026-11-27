import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/session_backend_bill.dart';
import '../models/session_close_eligibility.dart';
import '../services/main_backend_client.dart';
import 'main_operations_repository.dart';

class _BillCommand {
  _BillCommand(this.path, this.body, this.actorId)
    : key = List.generate(
        24,
        (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
  final String path, key, actorId;
  final JsonObject body;
}

/// Owns one session only. Mutations are single-flight and never automatically retried.
class MainSessionBillRepository extends ChangeNotifier {
  MainSessionBillRepository(this.operations, this.sessionId, this.branchId);
  final MainOperationsRepository operations;
  final String sessionId, branchId;
  SessionBackendBill? bill;
  SessionCloseEligibility? eligibility;
  String? error;
  String? closeError;
  String? cashierName;
  bool loading = false, sending = false, unavailable = false;
  bool closedConfirmed = false, _disposed = false;
  _BillCommand? _pending;
  bool get hasUncertainRequest => _pending != null;
  bool get canClose => bill?.paid == true && eligibility?.canClose == true;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  SessionBackendBill _parse(Object? value) {
    final result = SessionBackendBill.fromJson(jsonObject(value));
    if (result.sessionId != sessionId ||
        result.branchId != branchId ||
        (bill != null && result.id != bill!.id)) {
      throw const FormatException('Hóa đơn không khớp phiên đang xem.');
    }
    return result;
  }

  Future<void> refresh() async {
    if (loading || sending || _disposed) return;
    loading = true;
    error = null;
    _notify();
    try {
      final result = _parse(
        await operations.identity.request(
          'GET',
          '/api/v1/payments/bills?sessionId=${Uri.encodeQueryComponent(sessionId)}',
        ),
      );
      if (_disposed) return;
      bill = result;
      cashierName = null;
      if (result.payment?.cashierId case final String id) {
        cashierName = (await operations.actors.names([id]))[id];
      }
      eligibility = null;
      closeError = null;
      unavailable = false;
      if (result.paid || result.pending) _pending = null;
      try {
        eligibility = await operations.closeEligibility(sessionId, branchId);
        if (result.status == 'CLOSED' && await _orderingClosed()) {
          closedConfirmed = true;
        }
      } on SessionExpiredException {
        rethrow;
      } catch (_) {
        closeError = 'Đã tải hóa đơn; chưa xác minh được điều kiện đóng phiên.';
      }
    } on SessionExpiredException {
      rethrow;
    } catch (e) {
      bill = null;
      eligibility = null;
      unavailable =
          e is MainBackendException && {404, 503}.contains(e.statusCode);
      error = unavailable
          ? 'Backend chưa mở thanh toán theo hóa đơn phiên bàn.'
          : e is MainBackendException
          ? e.message
          : 'Chưa xác minh được hóa đơn. Vui lòng tải lại trước khi thu tiền.';
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> collectCash(int tendered, bool received) async {
    final current = _requireCollect();
    if (!received || tendered < current.total) {
      throw const AuthenticationException('Cần xác nhận đã nhận đủ tiền.');
    }
    _pending = _BillCommand(
      '/api/v1/payments/bills/${current.id}/payments/cash',
      {
        'sessionId': sessionId,
        'fingerprint': current.fingerprint,
        'amountTendered': tendered,
        'confirmReceived': true,
      },
      operations.identity.user!.id,
    );
    await retryUncertain();
  }

  Future<void> createQr() async {
    final current = _requireCollect();
    if (!current.qrAvailable) {
      throw const AuthenticationException(
        'Chưa có nhà cung cấp QR được cấu hình và xác minh.',
      );
    }
    _pending = _BillCommand(
      '/api/v1/payments/bills/${current.id}/payments/qr',
      {
        'sessionId': sessionId,
        'fingerprint': current.fingerprint,
        'providerCode': current.effectiveQrProvider,
      },
      operations.identity.user!.id,
    );
    await retryUncertain();
  }

  SessionBackendBill _requireCollect() {
    if (operations.identity.user?.canOperateCounter != true ||
        operations.identity.user?.mustChangePassword != false ||
        sending ||
        loading ||
        _pending != null ||
        bill?.canCollect != true) {
      throw const AuthenticationException(
        'Chưa thể tạo giao dịch mới. Hãy kiểm tra hóa đơn trước.',
      );
    }
    return bill!;
  }

  Future<void> retryUncertain() async {
    if (sending || _pending == null) return;
    if (operations.identity.user?.canOperateCounter != true ||
        operations.identity.user?.mustChangePassword != false ||
        operations.identity.user?.id != _pending!.actorId) {
      throw const AuthenticationException('Tài khoản chưa đủ quyền thu ngân.');
    }
    final request = _pending!;
    sending = true;
    error = null;
    _notify();
    try {
      final result = _parse(
        await operations.identity.request(
          'POST',
          request.path,
          body: request.body,
          headers: {'Idempotency-Key': request.key},
        ),
      );
      if (_disposed) return;
      bill = result;
      _pending = null;
      eligibility = null;
    } on SessionExpiredException {
      rethrow;
    } catch (e) {
      bill = null;
      eligibility = null;
      if (e is MainBackendException &&
          {400, 403, 409, 422}.contains(e.statusCode)) {
        _pending = null;
      }
      error = _pending != null
          ? 'Chưa rõ kết quả gửi. Không thu tiền lại; kiểm tra trạng thái hoặc gửi lại đúng yêu cầu cũ.'
          : e is AuthenticationException
          ? e.message
          : 'Giao dịch chưa được xác minh.';
      rethrow;
    } finally {
      sending = false;
      _notify();
    }
  }

  Future<void> queryQrProvider() async {
    final current = bill;
    if (sending ||
        loading ||
        current?.payment?.providerCode != 'PayOS' ||
        operations.identity.user?.canOperateCounter != true) {
      return;
    }
    sending = true;
    error = null;
    _notify();
    try {
      bill = _parse(
        await operations.identity.request(
          'POST',
          '/api/v1/payments/bills/${current!.id}/payments/${current.payment!.id}/query',
        ),
      );
      if (bill!.paid || bill!.pending) _pending = null;
      eligibility = null;
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      bill = null;
      error =
          'Chưa xác minh được kết quả payOS. Không thu lại tiền; tải lại giao dịch cũ.';
    } finally {
      sending = false;
      _notify();
    }
  }

  Future<SessionBackendBill> invoice() async {
    if (bill?.paid != true || sending) {
      throw const AuthenticationException(
        'Chưa có hóa đơn PAID được xác minh.',
      );
    }
    final invoice = _parse(
      await operations.identity.request(
        'GET',
        '/api/v1/payments/bills/${bill!.id}/invoice',
      ),
    );
    if (!invoice.paid) {
      throw const FormatException('Backend chưa xác nhận hóa đơn PAID.');
    }
    return invoice;
  }

  Future<JsonObject> history() async {
    if (bill == null) await refresh();
    if (bill == null) {
      throw const AuthenticationException(
        'Chưa xác minh được Bill để xem lịch sử.',
      );
    }
    final response = jsonObject(
      await operations.identity.request(
        'GET',
        '/api/v1/payments/bills/${bill!.id}/history?sessionId=${Uri.encodeQueryComponent(sessionId)}',
      ),
    );
    if (response['billId'] != bill!.id ||
        response['sessionId'] != sessionId ||
        response['branchId'] != branchId) {
      throw const FormatException('Lịch sử không khớp hóa đơn.');
    }
    final rows = jsonObjects(response['attempts']);
    final names = await operations.actors.names(
      rows.map((r) => r['cashierUserId']).whereType<String>(),
    );
    response['attempts'] = [
      for (final row in rows)
        {...row, 'cashierName': names[row['cashierUserId']]},
    ];
    return response;
  }

  Future<void> close() async {
    if (sending) return;
    if (operations.identity.user?.canOperateCounter != true) {
      throw const AuthenticationException('Tài khoản chưa đủ quyền thu ngân.');
    }
    await refresh();
    if (bill?.status == 'CLOSED' && await _orderingClosed()) {
      closedConfirmed = true;
      _notify();
      return;
    }
    if (!canClose) {
      throw const AuthenticationException(
        'Backend chưa xác nhận đủ thanh toán và phục vụ để đóng phiên.',
      );
    }
    sending = true;
    error = null;
    _notify();
    try {
      await operations.identity.request(
        'POST',
        '/api/v1/orders/qr/sessions/$sessionId/close',
        body: {},
      );
      final saved = _parse(
        await operations.identity.request(
          'GET',
          '/api/v1/payments/bills/${bill!.id}',
        ),
      );
      if (saved.status != 'CLOSED' || !await _orderingClosed()) {
        throw const AuthenticationException(
          'Chưa xác minh đủ hai service đã đóng phiên. Không cần thu tiền lại.',
        );
      }
      bill = saved;
      closedConfirmed = true;
    } finally {
      sending = false;
      _notify();
    }
  }

  Future<bool> _orderingClosed() async {
    final response = jsonObject(
      await operations.identity.request(
        'GET',
        '/api/v1/orders/qr/sessions/$sessionId/bill',
      ),
    );
    return response['sessionId'] == sessionId && response['status'] == 'Closed';
  }

  /// The screen that opened this bill can be popped (its exit animation still rebuilding) before the owner disposes the repository: a widget built
  /// in that window must not crash trying to listen to it, so listening to a disposed repository is a no-op.
  @override
  void addListener(VoidCallback listener) {
    if (_disposed) return;
    super.addListener(listener);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
