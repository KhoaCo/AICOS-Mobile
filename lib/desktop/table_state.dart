/// What a table looks like to the cashier, from what the Backend says: the table's own status, its open session and the amount still due.
enum TableState {
  free('Trống'),
  occupied('Có khách'),
  unpaid('Chưa thanh toán'),
  paid('Đã thanh toán'),
  outOfService('Ngừng phục vụ');

  const TableState(this.label);
  final String label;

  /// The order the legend lists them in.
  static const legend = [free, occupied, unpaid, paid, outOfService];
}

/// How the tables of an area are drawn: on the floor plan (when the manager placed them) or as a grid of cards.
enum TableMapMode {
  plan('Sơ đồ'),
  grid('Lưới');

  const TableMapMode(this.label);
  final String label;
}

/// The tabs of the table detail.
enum TableDetailTab {
  overview('Tổng quan'),
  orders('Chi tiết đơn'),
  history('Lịch sử thao tác');

  const TableDetailTab(this.label);
  final String label;
}

/// How long a table has been in use, as the cashier reads it ("Vừa mở", "12 phút", "1 giờ 05 phút").
String usageLabel(Duration used) {
  if (used.inMinutes < 1) return 'Vừa mở';
  final hours = used.inHours;
  final minutes = used.inMinutes % 60;
  return hours == 0
      ? '$minutes phút'
      : '$hours giờ ${minutes.toString().padLeft(2, '0')} phút';
}
