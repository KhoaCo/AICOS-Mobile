import 'main_operations.dart';

/// Advisory Backend reasons. This snapshot never authorizes a local close.
class SessionCloseEligibility {
  SessionCloseEligibility.fromJson(JsonObject json)
    : sessionId = json['sessionId'] as String,
      branchId = json['branchId'] as String,
      canClose = json['canClose'] as bool? ?? false,
      reasons = List<String>.unmodifiable(
        (json['reasons'] as List).cast<String>(),
      );

  final String sessionId, branchId;
  final bool canClose;
  final List<String> reasons;

  List<String> get labels => reasons
      .map(
        (reason) => switch (reason) {
          'qr.session_closed' => 'Phiên bàn đã đóng.',
          'qr.session_unsettled' => 'Còn lượt gọi món chưa thanh toán.',
          'qr.session_unserved' => 'Còn món chưa có xác nhận phục vụ.',
          'billing.not_settled' =>
            'Hóa đơn chưa được thanh toán và đồng bộ đầy đủ.',
          'qr.session_verification_required' =>
            'Cần xác minh hóa đơn tổng hợp và giao dịch trước khi đóng phiên.',
          _ => 'Hệ thống chưa xác nhận đủ điều kiện đóng phiên.',
        },
      )
      .toList(growable: false);
}
