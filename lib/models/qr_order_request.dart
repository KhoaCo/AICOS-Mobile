enum QrOrderStatus { pendingReview, accepted }

class QrOrderItem {
  const QrOrderItem({
    required this.name,
    required this.quantity,
    required this.options,
    required this.unitPrice,
    this.note,
  });

  final String name;
  final int quantity;
  final String options;
  final int unitPrice;
  final String? note;

  int get total => quantity * unitPrice;
}

class QrOrderRequest {
  const QrOrderRequest({
    required this.code,
    required this.tableCode,
    required this.createdAt,
    required this.timeLabel,
    required this.items,
    this.status = QrOrderStatus.pendingReview,
  });

  final String code;
  final String tableCode;
  final DateTime createdAt;
  final String timeLabel;
  final List<QrOrderItem> items;
  final QrOrderStatus status;

  int get itemCount => items.fold(0, (total, item) => total + item.quantity);
  int get total => items.fold(0, (total, item) => total + item.total);

  QrOrderRequest copyWith({QrOrderStatus? status}) => QrOrderRequest(
    code: code,
    tableCode: tableCode,
    createdAt: createdAt,
    timeLabel: timeLabel,
    items: items,
    status: status ?? this.status,
  );
}

abstract final class DemoQrOrders {
  static List<QrOrderRequest> build() => [
    QrOrderRequest(
      code: '#QR-092',
      tableCode: 'S07',
      createdAt: DateTime.now().subtract(const Duration(minutes: 2)),
      timeLabel: '2 phút trước',
      items: const [
        QrOrderItem(
          name: 'Phin Sữa Đá',
          quantity: 2,
          options: 'Size M · 70% đường · Bình thường',
          unitPrice: 39000,
        ),
        QrOrderItem(
          name: 'Trà Sen Vàng',
          quantity: 1,
          options: 'Size L · 50% đường · Ít đá',
          unitPrice: 55000,
          note: 'Không lấy hạt sen',
        ),
      ],
    ),
    QrOrderRequest(
      code: '#QR-093',
      tableCode: 'L02',
      createdAt: DateTime.now().subtract(const Duration(minutes: 4)),
      timeLabel: '4 phút trước',
      items: const [
        QrOrderItem(
          name: 'Trà Đào Cam Sả',
          quantity: 2,
          options: 'Size M · 70% đường · Ít đá',
          unitPrice: 50000,
        ),
      ],
    ),
    QrOrderRequest(
      code: '#QR-094',
      tableCode: 'B05',
      createdAt: DateTime.now().subtract(const Duration(minutes: 6)),
      timeLabel: '6 phút trước',
      items: const [
        QrOrderItem(
          name: 'Bạc Xỉu',
          quantity: 1,
          options: 'Size L · 50% đường · Ít đá',
          unitPrice: 49000,
        ),
      ],
    ),
  ];
}
