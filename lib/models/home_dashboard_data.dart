import 'demo_table_repository.dart';
import 'table_model.dart';

enum SupportRequestType { service, changeTable }

enum SupportRequestStatus { pending, accepted }

class ReadyOrder {
  const ReadyOrder({
    required this.tableCode,
    required this.orderCode,
    required this.itemName,
    required this.quantity,
    required this.note,
    required this.pickupLocation,
    required this.billPrinted,
    required this.paymentStatus,
    required this.total,
  });

  final String tableCode;
  final String orderCode;
  final String itemName;
  final int quantity;
  final String note;
  final String pickupLocation;
  final bool billPrinted;
  final String paymentStatus;
  final int total;
}

class SupportRequest {
  const SupportRequest({
    required this.tableCode,
    required this.title,
    required this.description,
    required this.timeLabel,
    required this.type,
    this.status = SupportRequestStatus.pending,
  });

  final String tableCode;
  final String title;
  final String description;
  final String timeLabel;
  final SupportRequestType type;
  final SupportRequestStatus status;

  SupportRequest copyWith({SupportRequestStatus? status}) => SupportRequest(
    tableCode: tableCode,
    title: title,
    description: description,
    timeLabel: timeLabel,
    type: type,
    status: status ?? this.status,
  );
}

class BarOrder {
  const BarOrder({
    required this.tableCode,
    required this.orderCode,
    required this.status,
    required this.summary,
    required this.timeLabel,
    required this.isPreparing,
  });

  final String tableCode;
  final String orderCode;
  final String status;
  final String summary;
  final String timeLabel;
  final bool isPreparing;
}

abstract final class HomeDashboardData {
  static const readyOrder = ReadyOrder(
    tableCode: 'N04',
    orderCode: '#BK-882',
    itemName: 'Cà phê Muối',
    quantity: 2,
    note: 'Ít đá, ít ngọt',
    pickupLocation: 'Quầy Bar tầng trệt',
    billPrinted: true,
    paymentStatus: 'Chưa thanh toán',
    total: 98000,
  );

  static const supportRequests = [
    SupportRequest(
      tableCode: 'S03',
      title: 'Khách gọi phục vụ',
      description: 'Yêu cầu thêm nước lọc & khăn lạnh',
      timeLabel: '2 phút trước',
      type: SupportRequestType.service,
    ),
    SupportRequest(
      tableCode: 'L02',
      title: 'Yêu cầu đổi bàn',
      description: 'Khách muốn chuyển vào khu vực trong nhà',
      timeLabel: '5 phút trước',
      type: SupportRequestType.changeTable,
    ),
  ];

  static List<BarOrder> get barOrders {
    final repository = DemoTableRepository.instance;
    final sources = [
      (repository.findByCode('S03')!, 0, '2 phút trước'),
      (repository.findByCode('S02')!, 1, '4 phút trước'),
    ];
    return sources.map((source) {
      final order = source.$1.orders[source.$2];
      return BarOrder(
        tableCode: source.$1.code,
        orderCode: order.code,
        status: order.barStatus.label,
        summary: '${order.itemCount} món',
        timeLabel: source.$3,
        isPreparing: order.barStatus == BarOrderStatus.preparing,
      );
    }).toList();
  }

  static const completedItemCount = 3;
  static const completedOrderCount = 2;
  static const newGuestTableCount = 1;
}
