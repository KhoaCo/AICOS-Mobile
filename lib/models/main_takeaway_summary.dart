class MainTakeawaySummary {
  MainTakeawaySummary.fromJson(Map<String, dynamic> json)
    : branchId = json['branchId'] as String,
      activeOrders = json['activeOrders'] as int,
      readyOrdersKnown = json['readyOrdersKnown'] != false,
      readyOrders = json['readyOrders'] as int {
    if (activeOrders < 0 || readyOrders < 0 || readyOrders > activeOrders) {
      throw const FormatException('Số liệu mang về không hợp lệ.');
    }
  }
  final String branchId;
  final int activeOrders, readyOrders;
  final bool readyOrdersKnown;
}
