import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../models/staff_notification.dart';
import '../../utils/display_formatters.dart';
import 'staff_notification_card.dart';

class MainNotificationsView extends StatelessWidget {
  const MainNotificationsView({required this.notifications, super.key});
  final List<JsonObject> notifications;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'Thông báo',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      if (notifications.isEmpty) const Text('Chưa có thông báo.'),
      for (final notice in notifications)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: StaffNotificationCard(
            notification: StaffNotification(
              id: notice['id'] as String,
              type: _type(notice['kind'] as String),
              priority: StaffNotificationPriority.normal,
              title: notice['title'] as String,
              message: notice['body'] as String,
              isRead: notice['isRead'] as bool,
              timeLabel: mainTime(
                DateTime.parse(notice['createdAtUtc'] as String).toLocal(),
              ),
            ),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(notice['title'] as String),
                content: Text(notice['body'] as String),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Đóng'),
                  ),
                ],
              ),
            ),
          ),
        ),
      const Text(
        'Đang hiển thị tối đa 30 thông báo mới nhất. Chưa cập nhật trạng thái đã đọc.',
      ),
    ],
  );

  StaffNotificationType _type(String kind) => switch (kind) {
    'OrderReady' => StaffNotificationType.orderReady,
    'TableBillRequested' => StaffNotificationType.paymentRequest,
    _ => StaffNotificationType.service,
  };
}
