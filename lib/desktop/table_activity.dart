import '../models/main_operations.dart';
import '../models/session_backend_bill.dart';
import '../utils/display_formatters.dart';

/// What happened at a table, for the "Lịch sử thao tác" tab.
enum TableActivityKind {
  opened,
  billRequested,
  ordered,
  ready,
  delivered,
  paid,
}

class TableActivity {
  const TableActivity(this.time, this.kind, this.title, [this.detail]);
  final DateTime time;
  final TableActivityKind kind;
  final String title;
  final String? detail;
}

/// The history of a table's session, built only from times the Backend gave (the session, its orders and its payment). Nothing is
/// invented: a step without a time (a discount, a cancelled order) is not listed. Newest first.
List<TableActivity> tableActivity({
  required MainTableSession session,
  required List<MainOrder> orders,
  required SessionBackendBill? bill,
}) {
  final out = <TableActivity>[
    TableActivity(
      session.openedAt,
      TableActivityKind.opened,
      'Mở phiên bàn ${session.tableCode}',
    ),
    if (session.billRequestedAt != null)
      TableActivity(
        session.billRequestedAt!,
        TableActivityKind.billRequested,
        session.billRequestedLabel == null
            ? 'Khách xin tính tiền'
            : 'Khách xin tính tiền · ${session.billRequestedLabel!.toLowerCase()}',
      ),
    for (final order in orders) ...[
      TableActivity(
        order.createdAt,
        TableActivityKind.ordered,
        'Gửi đơn ${order.code}',
        '${order.items.fold<int>(0, (n, i) => n + ((i['quantity'] as num?)?.toInt() ?? 0))} món · ${formatVnd(order.amount)}',
      ),
      if (order.readyAt != null)
        TableActivity(
          order.readyAt!,
          TableActivityKind.ready,
          'Đơn ${order.code} đã hoàn tất',
        ),
      if (order.deliveredAt != null)
        TableActivity(
          order.deliveredAt!,
          TableActivityKind.delivered,
          'Đã giao món đơn ${order.code}',
        ),
    ],
    if (bill != null && bill.paid && bill.payment?.paidAt != null)
      TableActivity(
        bill.payment!.paidAt!,
        TableActivityKind.paid,
        'Đã thanh toán ${bill.payment!.methodLabel}',
        formatVnd(bill.total),
      ),
  ];
  // Stable for equal times: the order of creation above is kept.
  final indexed = out.indexed.toList()
    ..sort((a, b) {
      final byTime = b.$2.time.compareTo(a.$2.time);
      return byTime != 0 ? byTime : b.$1.compareTo(a.$1);
    });
  return [for (final e in indexed) e.$2];
}
