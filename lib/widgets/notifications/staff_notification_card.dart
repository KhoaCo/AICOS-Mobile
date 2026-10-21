import 'package:flutter/material.dart';

import '../../models/staff_notification.dart';
import '../../theme/app_theme.dart';

class StaffNotificationCard extends StatelessWidget {
  const StaffNotificationCard({
    required this.notification,
    required this.onPressed,
    super.key,
  });

  final StaffNotification notification;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: notification.isRead
        ? Colors.white
        : AppColors.primaryFixed.withValues(alpha: .28),
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: _color.withValues(alpha: .12),
              child: Icon(_icon, color: _color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!notification.isRead)
                        const CircleAvatar(
                          radius: 4,
                          backgroundColor: AppColors.error,
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notification.message,
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${notification.timeLabel}${notification.tableCode == null ? '' : ' · Bàn ${notification.tableCode}'}',
                    style: const TextStyle(
                      color: AppColors.outline,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppColors.outline),
          ],
        ),
      ),
    ),
  );

  IconData get _icon => switch (notification.type) {
    StaffNotificationType.orderReady => Icons.room_service_outlined,
    StaffNotificationType.qrOrder => Icons.qr_code_2,
    StaffNotificationType.paymentRequest => Icons.payments_outlined,
    StaffNotificationType.service => Icons.notifications_active_outlined,
  };

  Color get _color => notification.priority == StaffNotificationPriority.urgent
      ? AppColors.error
      : AppColors.secondary;
}
