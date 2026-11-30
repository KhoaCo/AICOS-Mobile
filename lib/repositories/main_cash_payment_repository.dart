import '../models/authentication_models.dart';
import '../models/main_cash_payment.dart';
import '../models/main_operations.dart';
import '../services/main_backend_client.dart';
import 'main_operations_repository.dart';

/// Cash is recorded only after explicit staff confirmation; server owns settlement.
class MainCashPaymentRepository {
  MainCashPaymentRepository(this.operations);
  final MainOperationsRepository operations;

  Future<void> _requireContract() async {
    final user = operations.identity.user;
    if (user?.canOperateCounter != true || user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Chỉ thu ngân hoặc quản lý đã đổi mật khẩu được xác nhận nhận tiền.',
      );
    }
    try {
      final contract = jsonObject(
        await operations.identity.request(
          'GET',
          '/api/v1/payments/staff/capabilities',
        ),
      );
      if (contract['cashCollectionVersion'] != 1 ||
          contract['cashIdempotency'] != true ||
          contract['cashBlocksPendingOnline'] != true) {
        throw const AuthenticationException(
          'Chức năng thu tiền mặt chưa sẵn sàng. Vui lòng liên hệ quản lý.',
        );
      }
    } on MainBackendException catch (error) {
      if (error.statusCode != 404) rethrow;
      throw const AuthenticationException(
        'Chức năng thu tiền mặt cần cập nhật trước khi sử dụng.',
      );
    }
  }

  Future<MainOrder> prepare(String orderId, String branchId) async {
    await _requireContract();
    final order = await operations.order(orderId);
    if (order.type != 'Takeaway') {
      throw const AuthenticationException(
        'Đơn tại bàn cần thanh toán theo hóa đơn phiên, không thu riêng từng lượt.',
      );
    }
    if (order.id != orderId ||
        order.branchId != branchId ||
        !order.canCollectCash) {
      throw const AuthenticationException(
        'Đơn đã thay đổi hoặc không còn đủ điều kiện thu tiền. Vui lòng tải lại.',
      );
    }
    final payments = await operations.payments(orderId, branchId);
    if (payments.isNotEmpty &&
        payments.any(
          (p) => !{'Failed', 'Cancelled', 'Expired'}.contains(p['status']),
        )) {
      throw const AuthenticationException(
        'Đơn đã nhận tiền hoặc còn giao dịch chờ xử lý. Vui lòng đối soát trước.',
      );
    }
    final snapshot = await operations.settlement(orderId, branchId);
    if (snapshot == null ||
        snapshot.state != 'AwaitingPayment' ||
        snapshot.netReceived != 0) {
      throw const AuthenticationException(
        'Chưa xác minh được số tiền cần thu. Vui lòng tải lại và đối soát.',
      );
    }
    return order;
  }

  Future<MainCashReceipt> record(MainCashAttempt attempt) async {
    await _requireContract();
    if (operations.identity.user?.id != attempt.cashierId) {
      throw const SessionExpiredException();
    }
    if (attempt.amount <= 0 ||
        attempt.amount > 100000000 ||
        attempt.tendered < attempt.amount ||
        attempt.tendered > 100000000) {
      throw const AuthenticationException(
        'Tiền khách đưa phải đủ số tiền cần thu và không quá 100.000.000đ.',
      );
    }
    final current = await operations.order(attempt.orderId);
    if (current.branchId != attempt.branchId || current.type != 'Takeaway') {
      throw const AuthenticationException(
        'Không được thu tiền riêng Order tại bàn. Vui lòng dùng hóa đơn phiên.',
      );
    }
    final json = jsonObject(
      await operations.identity.request(
        'POST',
        attempt.transfer
            ? '/api/v1/payments/transactions/transfer'
            : '/api/v1/payments/transactions/cash',
        headers: {'Idempotency-Key': attempt.requestId},
        body: {
          'orderId': attempt.orderId,
          'branchId': attempt.branchId,
          'amount': attempt.amount,
          'amountTendered': attempt.tendered,
        },
      ),
    );
    return MainCashReceipt.fromJson(json, attempt);
  }
}
