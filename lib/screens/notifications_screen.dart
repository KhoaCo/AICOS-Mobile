import 'package:flutter/material.dart';

import '../models/staff_notification.dart';
import '../repositories/demo_notification_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/notifications/notification_filter_bar.dart';
import '../widgets/notifications/staff_notification_card.dart';
import 'table_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _repository = DemoNotificationRepository.instance;
  var _filter = NotificationFilter.all;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_refresh);
  }

  @override
  void dispose() {
    _repository.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  List<StaffNotification> get _visibleItems => _repository.items.where((item) {
    return switch (_filter) {
      NotificationFilter.all => true,
      NotificationFilter.unread => !item.isRead,
      NotificationFilter.urgent =>
        item.priority == StaffNotificationPriority.urgent,
    };
  }).toList();

  void _openNotification(StaffNotification notification) {
    _repository.markRead(notification.id);
    switch (notification.type) {
      case StaffNotificationType.orderReady:
        Navigator.pushReplacementNamed(context, '/orders');
      case StaffNotificationType.qrOrder:
        Navigator.pushReplacementNamed(context, '/home');
      case StaffNotificationType.paymentRequest:
      case StaffNotificationType.service:
        final tableCode = notification.tableCode;
        if (tableCode != null) {
          Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => TableDetailScreen(tableCode: tableCode),
            ),
          );
        }
    }
  }

  void _selectNavigation(int index) {
    if (index == 3) return;
    final route = switch (index) {
      0 => '/home',
      1 => '/tables',
      2 => '/orders',
      4 => '/profile',
      _ => null,
    };
    if (route != null) Navigator.pushReplacementNamed(context, route);
  }

  @override
  Widget build(BuildContext context) {
    final items = _visibleItems;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Thông báo',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              'Cập nhật vận hành trong ca',
              style: TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _repository.unreadCount == 0
                ? null
                : _repository.markAllRead,
            child: const Text('Đọc tất cả'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          NotificationFilterBar(
            selected: _filter,
            onSelected: (value) => setState(() => _filter = value),
          ),
          Expanded(
            child: items.isEmpty
                ? const _EmptyNotifications()
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) => StaffNotificationCard(
                      notification: items[index],
                      onPressed: () => _openNotification(items[index]),
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 3,
        notificationCount: _repository.unreadCount,
        onSelected: _selectNavigation,
      ),
    );
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.notifications_none, color: AppColors.outline, size: 44),
          SizedBox(height: 10),
          Text(
            'Không có thông báo phù hợp',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );
}
