import 'table_model.dart';

class TakeawayOrder {
  const TakeawayOrder({
    required this.code,
    required this.customerName,
    required this.pickupCode,
    required this.orderedAt,
    required this.barStatus,
    required this.items,
    required this.totalAmount,
  });

  final String code;
  final String customerName;
  final String pickupCode;
  final String orderedAt;
  final BarOrderStatus barStatus;
  final List<String> items;
  final int totalAmount;

  int get itemCount => items.length;
}

abstract final class DemoTakeawayOrders {
  static const initialOrders = [
    TakeawayOrder(
      code: 'MV-901',
      customerName: 'Anh Minh',
      pickupCode: 'A12',
      orderedAt: '15:05',
      barStatus: BarOrderStatus.waiting,
      items: ['Phin Sữa Đá x1', 'Croissant Bơ Tỏi x1'],
      totalAmount: 67000,
    ),
    TakeawayOrder(
      code: 'MV-902',
      customerName: 'Chị Ngọc',
      pickupCode: 'A13',
      orderedAt: '15:08',
      barStatus: BarOrderStatus.preparing,
      items: ['Trà Sen Vàng Hạt Sen x2'],
      totalAmount: 90000,
    ),
    TakeawayOrder(
      code: 'MV-903',
      customerName: 'Khách lẻ',
      pickupCode: 'A14',
      orderedAt: '15:12',
      barStatus: BarOrderStatus.completed,
      items: ['Bạc Xỉu Hạnh Nhân x1'],
      totalAmount: 45000,
    ),
  ];
}
