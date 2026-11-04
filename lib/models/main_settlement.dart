import 'main_operations.dart';

/// A read-only snapshot, never authorization to collect money or close a table.
class MainSettlement {
  MainSettlement.fromJson(JsonObject json)
    : orderId = json['orderId'] as String,
      branchId = json['branchId'] as String,
      state = json['state'] as String,
      netReceived = money(json['netReceived']);

  final String orderId, branchId, state;
  final int netReceived;

  String get label => switch (state) {
    'AwaitingPayment' => 'Chưa đủ thanh toán được ghi nhận',
    'Pending' => 'Còn giao dịch đang chờ',
    'AwaitingOrderSync' => 'Đã ghi nhận tiền · Chờ đồng bộ đơn',
    'ReconciliationRequired' => 'Cần thu ngân đối soát',
    'Settled' => 'Số liệu thanh toán đã khớp',
    _ => 'Chưa xác định kết quả đối soát',
  };
}
