import '../models/authentication_models.dart';
import '../models/session_payment_review.dart';
import '../models/session_close_eligibility.dart';
import 'main_table_detail_repository.dart';

/// Reuses only the explicitly read-only, advisory Payments GET contract.
class MainSessionPaymentReviewRepository {
  MainSessionPaymentReviewRepository(this.details);
  final MainTableDetailRepository details;

  Future<SessionPaymentReview> load() async {
    if (details.source.identity.user?.canOperateCounter != true) {
      throw const AuthenticationException(
        'Tài khoản chưa đủ quyền đối soát giao dịch.',
      );
    }
    final expectedSession = details.sessionId;
    if (expectedSession == null || details.isLoading) {
      throw const AuthenticationException(
        'Phiên bàn chưa sẵn sàng. Vui lòng tải lại.',
      );
    }
    await details.refresh();
    _ensureSession(expectedSession);
    final scope = sessionPaymentReviewScope(details.table);
    final orders = Map<String, String>.of(details.orderIds).entries.toList();
    final lines = <SessionPaymentReviewLine>[];
    for (var offset = 0; offset < orders.length; offset += 3) {
      lines.addAll(
        await Future.wait(
          orders.skip(offset).take(3).map((order) async {
            try {
              final settlement = await details.source.settlement(
                order.value,
                details.diningTable.branchId,
              );
              return SessionPaymentReviewLine(
                orderCode: order.key,
                settlement: settlement,
              );
            } on SessionExpiredException {
              rethrow;
            } catch (_) {
              // Missing/denied/malformed data is unknown, never an unpaid or settled result.
              return SessionPaymentReviewLine(orderCode: order.key);
            }
          }),
        ),
      );
    }
    SessionCloseEligibility? eligibility;
    try {
      eligibility = await details.source.closeEligibility(
        expectedSession,
        details.diningTable.branchId,
      );
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      // Older/unavailable Backend must never become permission to close.
    }
    await details.refresh();
    _ensureSession(expectedSession);
    if (scope != sessionPaymentReviewScope(details.table) ||
        orders.any((order) => details.orderIds[order.key] != order.value) ||
        orders.length != details.orderIds.length) {
      throw const AuthenticationException(
        'Các lượt gọi món đã thay đổi. Vui lòng kiểm tra giao dịch lại.',
      );
    }
    return SessionPaymentReview(
      scope: scope,
      lines: List.unmodifiable(lines),
      closeEligibility: eligibility,
    );
  }

  void _ensureSession(String expected) {
    if (details.loadError != null ||
        details.sessionId != expected ||
        !details.sessionVerified) {
      throw const AuthenticationException(
        'Không xác minh được đúng phiên bàn. Vui lòng tải lại.',
      );
    }
  }
}
