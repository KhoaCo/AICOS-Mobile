import '../models/main_operations.dart';

/// Where an order stands for the people working it, in the words of the Đơn hàng page. One state per order, taken in this order: a
/// cancelled order; a takeaway order not yet paid (its money comes first); then how far the drinks have got; a served order that is
/// still unpaid; a finished one.
enum WorkStatus {
  waiting('Chờ nhận'),
  brewing('Đang pha chế'),
  serving('Chờ phục vụ'),
  unpaid('Chờ thanh toán'),
  done('Hoàn thành'),
  cancelled('Đã hủy');

  const WorkStatus(this.label);
  final String label;

  static WorkStatus of(MainOrder o) {
    if (o.isVoid) return cancelled;
    final owes =
        o.paymentStatus == 'Unpaid' || o.paymentStatus == 'PartiallyPaid';
    if (o.type == 'Takeaway' && owes) return unpaid;
    return switch (o.status) {
      'Pending' || 'Confirmed' => waiting,
      'Preparing' => brewing,
      'Ready' when o.deliveredAt == null => serving,
      _ => owes ? unpaid : done,
    };
  }
}

/// The chips above the order table.
enum WorkFilter {
  all('Tất cả'),
  waiting('Chờ nhận'),
  brewing('Đang pha chế'),
  serving('Chờ phục vụ'),
  unpaid('Chờ thanh toán'),
  takeaway('Mang đi');

  const WorkFilter(this.label);
  final String label;

  bool matches(MainOrder o) => switch (this) {
    all => true,
    waiting => WorkStatus.of(o) == WorkStatus.waiting,
    brewing => WorkStatus.of(o) == WorkStatus.brewing,
    serving => WorkStatus.of(o) == WorkStatus.serving,
    unpaid => WorkStatus.of(o) == WorkStatus.unpaid,
    takeaway => o.type == 'Takeaway',
  };
}
