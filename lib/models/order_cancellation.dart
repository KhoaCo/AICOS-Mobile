import 'main_operations.dart';

class OrderCancellationOperation {
  OrderCancellationOperation.fromJson(JsonObject json)
    : id = json['id'] as String,
      orderId = json['orderId'] as String,
      sessionId = json['sessionId'] as String,
      branchId = json['branchId'] as String,
      state = json['state'] as String,
      reason = json['reason'] as String,
      reasonCode = json['reasonCode'] as String?,
      version = json['version'] as int,
      active = json['active'] as bool,
      scope = json['scope'] as String? ?? 'ORDER',
      completedAt = DateTime.tryParse(
        json['completedAtUtc']?.toString() ?? '',
      ) {
    if (!{'ORDER', 'LINES'}.contains(scope) ||
        !{
          'QUEUED',
          'RESERVED',
          'APPLIED',
          'ABORTING',
          'COMPLETED',
          'REJECTED',
          'ABORTED',
        }.contains(state) ||
        active !=
            {'QUEUED', 'RESERVED', 'APPLIED', 'ABORTING'}.contains(state) ||
        version < 0 ||
        id.isEmpty ||
        active == (completedAt != null)) {
      throw const FormatException('Chưa xác minh được kết quả hủy đơn.');
    }
  }
  final String id, orderId, sessionId, branchId, state, reason;
  final String? reasonCode;
  final int version;
  final bool active;

  /// ORDER cancels the whole order; LINES reduces some lines and keeps the order alive.
  final String scope;
  final DateTime? completedAt;
  bool get reducesLines => scope == 'LINES';
  String get label => reducesLines
      ? switch (state) {
          'COMPLETED' => 'Đã hủy bớt món và cập nhật phiếu Bar',
          'REJECTED' =>
            'Không hủy bớt được; Bar đã nhận hoặc phiếu đã đổi, cần Bar hoặc quản lý kiểm tra',
          'ABORTED' => 'Đã dừng yêu cầu hủy bớt; tải lại đơn để kiểm tra',
          'APPLIED' => 'Đang chờ Bar xác nhận cập nhật phiếu',
          'ABORTING' => 'Đang đối soát yêu cầu; chưa hoàn tất',
          _ => 'Đang kiểm tra và giữ phiếu tại Bar',
        }
      : switch (state) {
          'COMPLETED' => 'Đã hủy đơn và phiếu Bar',
          'REJECTED' =>
            'Không được hủy trực tiếp; cần Bar hoặc quản lý kiểm tra',
          'ABORTED' => 'Đã dừng yêu cầu hủy; tải lại đơn để kiểm tra',
          'APPLIED' => 'Đang chờ Bar xác nhận hủy',
          'ABORTING' => 'Đang đối soát yêu cầu; chưa hoàn tất',
          _ => 'Đang kiểm tra và giữ phiếu tại Bar',
        };
}

class OrderCancellationView {
  OrderCancellationView.fromJson(JsonObject json)
    : orderId = json['orderId'] as String,
      branchId = json['branchId'] as String,
      sessionId = json['sessionId'] as String?,
      code = json['orderCode'] as String,
      fingerprint = json['fingerprint'] as String,
      canRequest = json['canRequest'] as bool,
      reasonCode = json['reasonCode'] as String?,
      operation = json['operation'] == null
          ? null
          : OrderCancellationOperation.fromJson(jsonObject(json['operation'])) {
    // A finished line reduction does not cancel the order, so the order can still be requested again.
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(fingerprint) ||
        canRequest &&
            (sessionId == null ||
                reasonCode != null ||
                operation?.active == true ||
                operation?.state == 'COMPLETED' &&
                    operation?.reducesLines != true)) {
      throw const FormatException('Chưa xác minh được điều kiện hủy đơn.');
    }
  }
  final String orderId, branchId, code, fingerprint;
  final String? sessionId, reasonCode;
  final bool canRequest;
  final OrderCancellationOperation? operation;
}
