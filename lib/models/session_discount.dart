import 'main_operations.dart';

class SessionDiscount {
  SessionDiscount.fromJson(JsonObject json)
    : sessionId = json['sessionId'] as String,
      branchId = json['branchId'] as String,
      tableCode = json['tableCode'] as String,
      fingerprint = json['fingerprint'] as String,
      revision = json['revision'] as int,
      subtotal = wholeVnd(json['subtotal']),
      discount = wholeVnd(json['discount']),
      total = wholeVnd(json['total']),
      canEdit = json['canEdit'] == true,
      reviewRequired = json['reviewRequired'] == true,
      reasonCode = json['reasonCode'] as String?,
      mode = json['mode'] as String?,
      value = json['value'] as num?,
      operationId = json['operationId'] as String? {
    if (revision < 0 ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(fingerprint) ||
        subtotal < discount ||
        total != subtotal - discount ||
        total <= 0 ||
        revision > 0 &&
            (operationId == null ||
                !{'AMOUNT', 'PERCENT'}.contains(mode) ||
                value == null ||
                !value!.isFinite ||
                value! < 0)) {
      throw const FormatException('Dữ liệu giảm giá không hợp lệ.');
    }
  }

  final String sessionId, branchId, tableCode, fingerprint;
  final int revision, subtotal, discount, total;
  final bool canEdit, reviewRequired;
  final String? reasonCode, mode, operationId;
  final num? value;

  String get blockedMessage => switch (reasonCode) {
    'discount.promotion_exists' =>
      'Phiên đang có khuyến mãi. Chưa hỗ trợ cộng dồn giảm giá thủ công.',
    'discount.transfer_pending' =>
      'Phiên đang chờ đồng bộ chuyển bàn. Kiểm tra lại sau khi hoàn tất.',
    'discount.reconciliation' =>
      'Giảm giá hiện có chưa khớp lịch sử. Cần quản lý đối soát.',
    _ => 'Bill đang khóa, thu tiền hoặc đã thanh toán. Không thể sửa giảm giá.',
  };
}
