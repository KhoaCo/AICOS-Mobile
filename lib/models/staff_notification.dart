enum StaffNotificationType { orderReady, qrOrder, paymentRequest, service }

enum StaffNotificationPriority { normal, urgent }

class StaffNotification {
  const StaffNotification({
    required this.id,
    required this.type,
    required this.priority,
    required this.title,
    required this.message,
    required this.timeLabel,
    this.tableCode,
    this.isRead = false,
  });

  final String id;
  final StaffNotificationType type;
  final StaffNotificationPriority priority;
  final String title;
  final String message;
  final String timeLabel;
  final String? tableCode;
  final bool isRead;

  StaffNotification copyWith({bool? isRead}) => StaffNotification(
    id: id,
    type: type,
    priority: priority,
    title: title,
    message: message,
    timeLabel: timeLabel,
    tableCode: tableCode,
    isRead: isRead ?? this.isRead,
  );
}
