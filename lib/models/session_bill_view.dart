import 'table_model.dart';

/// Display amounts only. An Ordering aggregate is not a verified Payments Bill.
class SessionBillAmounts {
  const SessionBillAmounts({
    this.subtotal,
    this.discount,
    this.tax,
    this.serviceFee,
    this.total,
    this.paid,
    this.due,
  });
  final int? subtotal, discount, tax, serviceFee, total, paid, due;
}

typedef SessionBillLine = ({TableOrderRound order, OrderItem item});

List<SessionBillLine> sessionBillLines(TableModel table) => [
  for (final order in table.orders.where((order) => !order.isCancelled))
    for (final item in order.items)
      if (!(item.statusKnown && item.status == OrderItemStatus.cancelled))
        (order: order, item: item),
];

int sessionBillQuantity(TableModel table) =>
    sessionBillLines(table).fold(0, (sum, line) => sum + line.item.quantity);
