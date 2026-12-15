import 'main_operations.dart';

/// Backend verdict on closing a session whose every round was cancelled and that never produced money.
class SessionNoChargeClose {
  SessionNoChargeClose.fromJson(JsonObject json)
    : sessionId = json['sessionId'] as String,
      branchId = json['branchId'] as String,
      tableCode = json['tableCode'] as String,
      eligible = json['eligible'] == true,
      reasons = [
        for (final r in (json['reasons'] as List? ?? const [])) r as String,
      ] {
    if (eligible && reasons.isNotEmpty) {
      throw const FormatException(
        'Kết quả đóng phiên không thu tiền mâu thuẫn.',
      );
    }
  }

  final String sessionId, branchId, tableCode;
  final bool eligible;
  final List<String> reasons;

  String get blockedMessage => switch (reasons.firstOrNull) {
    'session.has_live_orders' => 'Còn đơn chưa hủy. Hủy hết các đơn trước.',
    'order.cancel_pending' => 'Còn yêu cầu hủy đang chờ Bar xác nhận.',
    'session.no_orders' => 'Phiên chưa có đơn nào.',
    'billing.bill_exists' ||
    'billing.attempt_exists' ||
    'billing.checkout_exists' ||
    'payment.exists' ||
    'session.money_touched' =>
      'Phiên đã có thao tác thu tiền. Cần xử lý theo hóa đơn, không đóng không thu tiền được.',
    'session.cancellation_unverified' ||
    'session.not_cancelled' => 'Có đơn chưa được hủy theo quy trình an toàn.',
    'payments.unavailable' =>
      'Chưa xác minh được với dịch vụ thanh toán. Vui lòng thử lại.',
    'qr.session_closed' => 'Phiên đã đóng.',
    _ => 'Hệ thống chưa xác nhận đủ điều kiện đóng phiên không thu tiền.',
  };
}
