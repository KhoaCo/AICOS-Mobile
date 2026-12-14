import 'package:flutter/foundation.dart';
import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../repositories/main_identity_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/payment_checkout_urls.dart';
import '../utils/vietqr_payload.dart';

/// One order obligation; cold start recovers by orderId before permitting create.
class MainTakeawayQrRepository extends ChangeNotifier {
  MainTakeawayQrRepository(
    this.identity,
    this.orderId,
    this.branchId, {
    this.providerCode = 'Mock',
  }) {
    if (!{'Mock', 'ZaloPay', 'PayOS'}.contains(providerCode)) {
      throw ArgumentError('Unsupported QR provider');
    }
  }
  final String providerCode;
  bool get sandbox => providerCode == 'ZaloPay';
  bool get production => providerCode == 'PayOS';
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
  bool get available =>
      snapshot?['available'] == true || snapshot?['attempt'] != null;

  /// Staff may cancel an unpaid payOS QR so the customer can pay cash; Backend re-checks with payOS and refuses if money arrived.
  bool get canCancelQr =>
      !busy &&
      !creating &&
      production &&
      state == 'Pending' &&
      snapshot?['attempt'] != null;
  bool get released => state == 'Released';
  bool get canCreate =>
      !busy && error == null && available && snapshot?['canCreate'] == true;
  String? get payload =>
      state == 'Pending' ? (snapshot?['qrPayload'] as String?) : null;

  /// The bank (VietQR) payload a banking app scans: only for a pending payOS attempt, in the declared format, and only when it
  /// is a dynamic QR for exactly the amount shown. Never derived from [payload]; null means "no bank QR", not an error.
  String? get bankQrPayload {
    final raw = snapshot?['bankQrPayload'];
    final amount = snapshot?['amount'];
    if (!production ||
        state != 'Pending' ||
        raw is! String ||
        snapshot?['bankQrFormat'] != vietQrFormat ||
        amount is! num ||
        !isVietQrPayload(raw, amount: amount.toInt())) {
      return null;
    }
    return raw;
  }

  String get path =>
      '/api/v1/payments/staff/takeaway/${Uri.encodeComponent(orderId)}/${production
          ? 'payos'
          : sandbox
          ? 'online'
          : 'qr'}';
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  JsonObject _parse(Object? raw) {
    final value = jsonObject(raw);
    if (value['version'] !=
            (production
                ? 3
                : sandbox
                ? 2
                : 1) ||
        value['orderId'] != orderId ||
        value['branchId'] != branchId ||
        value['providerCode'] != providerCode ||
        value['providerIsTest'] != !production ||
        !{
          'None',
          'Pending',
          'Confirmed',
          'Failed',
          'Released',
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
    // A new QR may be made when none was ever made or the last one was cancelled (an older Backend allows only the first case).
    if (value['canCreate'] == true &&
        (!{'None', 'Released'}.contains(value['state']) ||
            attempt != null ||
            value['available'] != true)) {
      throw const FormatException('Quyền tạo QR không khớp trạng thái.');
    }
    if (attempt != null &&
        (attempt['orderId'] != orderId ||
            attempt['branchId'] != branchId ||
            attempt['method'] != providerCode ||
            attempt['amount'] != amount)) {
      throw const FormatException('Giao dịch QR không khớp đơn.');
    }
    if (value['state'] == 'Confirmed' &&
        (attempt?['status'] != 'Succeeded' ||
            attempt?['method'] != providerCode ||
            DateTime.tryParse('${attempt?['paidAtUtc']}') == null ||
            (attempt?['transactionRef'] as String? ?? '').trim().isEmpty ||
            (attempt?['refundedAmount'] as num? ?? 0) != 0 ||
            attempt?['requiresReconciliation'] == true)) {
      throw const FormatException('Chưa có bằng chứng nhận tiền.');
    }
    if (value['qrPayload'] != null) {
      final uri = Uri.tryParse(value['qrPayload'] as String);
      final validSandbox =
          uri?.scheme == 'https' &&
          uri?.host == 'qcgateway.zalopay.vn' &&
          uri?.port == 443 &&
          uri?.userInfo == '' &&
          value['qrPayload'] == attempt?['checkoutUrl'];
      final mockPayload =
          uri?.scheme == 'aicos-mock' &&
          uri?.host == 'payment' &&
          uri?.path == '/${attempt?['transactionRef']}' &&
          uri?.queryParameters['amount'] == '${amount.toInt()}';
      final validPayOs =
          isPayOsCheckoutUrl(value['qrPayload'] as String) &&
          value['qrPayload'] == attempt?['checkoutUrl'];
      if (value['state'] != 'Pending' ||
          attempt?['method'] != providerCode ||
          !(production
              ? validPayOs
              : sandbox
              ? validSandbox
              : mockPayload)) {
        throw const FormatException(
          'Payload QR không khớp giao dịch thử nghiệm.',
        );
      }
    }
    return value;
  }

  /// Asks Backend to cancel the unpaid payOS QR. The QR is kept unless payOS itself confirms the link holds no money.
  Future<void> cancelQr() async {
    if (!canCancelQr || _disposed) return;
    final id = jsonObject(snapshot!['attempt'])['id'] as String;
    busy = true;
    error = null;
    _notify();
    try {
      snapshot = _parse(
        await identity.request(
          'POST',
          '$path/${Uri.encodeComponent(id)}/cancel?branchId=${Uri.encodeQueryComponent(branchId)}',
        ),
      );
    } on SessionExpiredException {
      rethrow;
    } on MainBackendException catch (e) {
      final message = switch (e.errorCode) {
        'payment.payos_paid' =>
          'payOS ghi nhận đã có tiền cho QR này nên chưa hủy. Kiểm tra lại trạng thái, không thu tiền mặt.',
        'payment.payos_cancel_unconfirmed' =>
          'payOS chưa xác nhận hủy QR. QR được giữ nguyên; thử lại sau, không thu tiền mặt.',
        _ => 'Chưa hủy được QR. QR được giữ nguyên.',
      };
      busy = false;
      await refresh();
      error = message;
    } catch (_) {
      busy = false;
      await refresh();
      error = 'Chưa hủy được QR. QR được giữ nguyên.';
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> queryProvider() async {
    if ((!sandbox && !production) ||
        busy ||
        _disposed ||
        snapshot?['attempt'] == null) {
      return;
    }
    final id = jsonObject(snapshot!['attempt'])['id'] as String;
    busy = true;
    error = null;
    _notify();
    try {
      snapshot = _parse(
        await identity.request(
          'POST',
          '$path/${Uri.encodeComponent(id)}/query?branchId=${Uri.encodeQueryComponent(branchId)}',
        ),
      );
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      snapshot = null;
      error =
          'Chưa xác minh được kết quả từ $providerCode. Không thu lại tiền; tải lại giao dịch cũ.';
    } finally {
      busy = false;
      _notify();
    }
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
          ? 'Hệ thống chưa hỗ trợ QR mang về.'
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
    // Stable across app restarts; Backend binds actor/order/branch/amount and, while an attempt is live, answers with that one (never a
    // second live attempt). After a cancelled attempt the same key asks for a new one: the Backend looks at the live attempts, not at the key.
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
