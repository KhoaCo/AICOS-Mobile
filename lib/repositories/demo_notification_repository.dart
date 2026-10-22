import 'package:flutter/foundation.dart';

import '../models/staff_notification.dart';

class DemoNotificationRepository extends ChangeNotifier {
  DemoNotificationRepository._() : _items = _buildDemoItems();

  static final instance = DemoNotificationRepository._();

  final List<StaffNotification> _items;

  List<StaffNotification> get items => List.unmodifiable(_items);
  int get unreadCount => _items.where((item) => !item.isRead).length;

  void markRead(String id) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0 || _items[index].isRead) return;
    _items[index] = _items[index].copyWith(isRead: true);
    notifyListeners();
  }

  void markAllRead() {
    var changed = false;
    for (var index = 0; index < _items.length; index++) {
      if (!_items[index].isRead) {
        _items[index] = _items[index].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void resetDemoData() {
    _items
      ..clear()
      ..addAll(_buildDemoItems());
    notifyListeners();
  }

  static List<StaffNotification> _buildDemoItems() => <StaffNotification>[
    const StaffNotification(
      id: 'notification_001',
      type: StaffNotificationType.paymentRequest,
      priority: StaffNotificationPriority.urgent,
      title: 'Bàn S02 yêu cầu thanh toán',
      message: 'Lượt #BK-885 đang chờ Thu ngân xử lý.',
      timeLabel: '1 phút trước',
      tableCode: 'S02',
    ),
    const StaffNotification(
      id: 'notification_002',
      type: StaffNotificationType.orderReady,
      priority: StaffNotificationPriority.urgent,
      title: 'Món đã sẵn sàng phục vụ',
      message: 'Order #BK-887 tại bàn S03 có món Bar vừa hoàn tất.',
      timeLabel: '2 phút trước',
      tableCode: 'S03',
    ),
    const StaffNotification(
      id: 'notification_003',
      type: StaffNotificationType.qrOrder,
      priority: StaffNotificationPriority.normal,
      title: 'Có order QR mới',
      message: 'Khách tại bàn S07 vừa gửi order #QR-092.',
      timeLabel: '4 phút trước',
      tableCode: 'S07',
    ),
    const StaffNotification(
      id: 'notification_004',
      type: StaffNotificationType.service,
      priority: StaffNotificationPriority.normal,
      title: 'Khách gọi phục vụ',
      message: 'Bàn L02 yêu cầu thêm nước lọc.',
      timeLabel: '8 phút trước',
      tableCode: 'L02',
      isRead: true,
    ),
  ];
}
