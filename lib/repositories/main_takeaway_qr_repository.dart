import 'package:flutter/foundation.dart';
import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../repositories/main_identity_repository.dart';
import '../services/main_backend_client.dart';

/// One order obligation; cold start recovers by orderId before permitting create.
class MainTakeawayQrRepository extends ChangeNotifier {
  MainTakeawayQrRepository(this.identity, this.orderId, this.branchId);
  final MainIdentityRepository identity;
  final String orderId, branchId;
  JsonObject? snapshot;
  String? error;
  bool busy = false, creating = false, _disposed = false;
  String get state => creating
      ? 'Creating'
      : error != null
      ? 'Unknown'
      : snapshot?['state'] as String? ?? 'Unknown';
  bool get available => snapshot?['available'] == true;
  bool get canCreate =>
      !busy && error == null && available && snapshot?['canCreate'] == true;
  String? get payload =>
      state == 'Pending' ? (snapshot?['qrPayload'] as String?) : null;
  String get path =>
      '/api/v1/payments/staff/takeaway/${Uri.encodeComponent(orderId)}/qr';
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  JsonObject _parse(Object? raw) {
    final value = jsonObject(raw);
    if (value['version'] != 1 ||
        value['orderId'] != orderId ||
        value['branchId'] != branchId ||
        value['providerCode'] != 'Mock' ||
        value['providerIsTest'] != true ||
        !{
          'None',
          'Pending',
          'Confirmed',
          'Failed',
          'Unknown',
        }.contains(value['state'])) {
      throw const FormatException('Contract QR mang về không hợp lệ.');
    }
    final amount = value['amount'];
    if (amount is! num ||
        !amount.isFinite ||
        amount <= 0 ||
        amount != amount.round()) {
      throw const FormatException('Số tiền QR không hợp lệ.');
    }
    final attempt = value['attempt'] == null
        ? null
        : jsonObject(value['attempt']);
    if (value['canCreate'] == true &&
        (value['state'] != 'None' ||
            attempt != null ||
            value['available'] != true)) {
      throw const FormatException('Quyền tạo QR không khớp trạng thái.');
    }
    if (attempt != null &&
        (attempt['orderId'] != orderId ||
            attempt['branchId'] != branchId ||
            attempt['amount'] != amount)) {
      throw const FormatException('Giao dịch QR không khớp đơn.');
    }
    if (value['state'] == 'Confirmed' &&
        (attempt?['status'] != 'Succeeded' ||
            attempt?['method'] != 'Mock' ||
            DateTime.tryParse('${attempt?['paidAtUtc']}') == null ||
            (attempt?['transactionRef'] as String? ?? '').trim().isEmpty ||
            (attempt?['refundedAmount'] as num? ?? 0) != 0 ||
            attempt?['requiresReconciliation'] == true)) {
      throw const FormatException('Chưa có bằng chứng nhận tiền.');
    }
    if (value['qrPayload'] != null) {
      final uri = Uri.tryParse(value['qrPayload'] as String);
      if (value['state'] != 'Pending' ||
          attempt?['method'] != 'Mock' ||
          uri?.scheme != 'aicos-mock' ||
          uri?.host != 'payment' ||
          uri?.path != '/${attempt?['transactionRef']}' ||
          uri?.queryParameters['amount'] != '${amount.toInt()}') {
        throw const FormatException(
          'Payload QR không khớp giao dịch thử nghiệm.',
        );
      }
    }
    return value;
  }

  Future<void> refresh() async {
    if (busy || _disposed) return;
    busy = true;
    error = null;
    _notify();
    try {
      snapshot = _parse(
        await identity.request(
          'GET',
          '$path?branchId=${Uri.encodeQueryComponent(branchId)}',
        ),
      );
    } on SessionExpiredException {
      rethrow;
    } on MainBackendException catch (e) {
      snapshot = null;
      error = e.statusCode == 404
          ? 'Backend chưa hỗ trợ QR mang về.'
          : 'Chưa xác định trạng thái QR. Hãy kiểm tra lại, không thu lại tiền.';
    } catch (_) {
      snapshot = null;
      error = 'Chưa xác minh được giao dịch QR. Vui lòng kiểm tra lại.';
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> create() async {
    if (busy || _disposed) return;
    await refresh();
    if (!canCreate) return;
    final actor = identity.user?.id;
    if (actor == null) {
      throw const AuthenticationException('Vui lòng đăng nhập lại.');
    }
    // Stable across app restarts; Backend binds actor/order/branch/amount and never creates a second attempt.
    final key =
        'qr_${orderId.replaceAll('-', '')}_${actor.replaceAll('-', '')}';
    creating = true;
    busy = true;
    error = null;
    _notify();
    try {
      snapshot = _parse(
        await identity.request(
          'POST',
          path,
          body: {'branchId': branchId, 'amount': snapshot!['amount']},
          headers: {'Idempotency-Key': key},
        ),
      );
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      snapshot = null;
      error =
          'Chưa xác định kết quả tạo QR. Kiểm tra lại trước khi thao tác tiếp.';
    } finally {
      creating = false;
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
