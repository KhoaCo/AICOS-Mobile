import 'package:flutter/material.dart';

import '../../models/customer_loyalty.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_common.dart';

/// Notifications about the member's orders, points and vouchers, with "Đánh dấu đã đọc".
class CustomerNotificationsScreen extends StatefulWidget {
  const CustomerNotificationsScreen({
    required this.repository,
    required this.active,
    super.key,
  });

  final CustomerRepository repository;
  final bool active;

  @override
  State<CustomerNotificationsScreen> createState() =>
      _CustomerNotificationsScreenState();
}

class _CustomerNotificationsScreenState
    extends State<CustomerNotificationsScreen> {
  late Future<List<CustomerNotification>> _items = widget.repository
      .notifications();

  @override
  void didUpdateWidget(CustomerNotificationsScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      setState(() {
        _items = widget.repository.notifications();
      });
    }
  }

  Future<void> _readAll() async {
    await widget.repository.markAllRead();
    if (mounted) {
      setState(() {
        _items = widget.repository.notifications();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<CustomerNotification>>(
      future: _items,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snap.data!;
        if (items.isEmpty) {
          return const CustomerEmptyState(
            icon: Icons.notifications_none,
            title: 'Chưa có thông báo',
          );
        }
        final unread = items.where((n) => !n.read).length;
        return ListView(
          children: [
            CustomerSectionTitle(
              unread > 0 ? '$unread thông báo mới' : 'Đã đọc hết',
              trailing: unread > 0
                  ? TextButton(
                      onPressed: _readAll,
                      child: const Text('Đánh dấu đã đọc'),
                    )
                  : null,
            ),
            for (final n in items)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                decoration: BoxDecoration(
                  color: n.read
                      ? AppColors.surfaceContainerLowest
                      : AppColors.primaryFixed,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  leading: Icon(
                    n.read
                        ? Icons.notifications_none
                        : Icons.notifications_active,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    n.title,
                    style: TextStyle(
                      fontWeight: n.read ? FontWeight.w500 : FontWeight.w700,
                    ),
                  ),
                  subtitle: Text('${n.body}\n${customerDate(n.at)}'),
                  isThreeLine: true,
                ),
              ),
          ],
        );
      },
    );
  }
}
