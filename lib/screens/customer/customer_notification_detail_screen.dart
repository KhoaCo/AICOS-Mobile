import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_state_views.dart';
import 'customer_history_screen.dart';

/// One notification of a member whose order is no longer at the table (paid and closed): what the Backend said, and the purchase it is about
/// when the history has it. Never the same page for every notification.
class CustomerNotificationDetailScreen extends StatefulWidget {
  const CustomerNotificationDetailScreen({
    required this.hub,
    required this.note,
    super.key,
  });
  final CustomerHub hub;
  final CustomerNotification note;

  @override
  State<CustomerNotificationDetailScreen> createState() =>
      _CustomerNotificationDetailScreenState();
}

class _CustomerNotificationDetailScreenState
    extends State<CustomerNotificationDetailScreen> {
  @override
  void initState() {
    super.initState();
    // The order may have been paid a moment ago: read the history again so it is there.
    Future.microtask(() => widget.hub.account.load(silent: true));
  }

  CustomerPastOrder? _purchase() {
    final code = widget.note.orderCode;
    if (code == null) return null;
    for (final order in widget.hub.account.history) {
      if (order.code == code) return order;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final note = widget.note;
    return Scaffold(
      appBar: AppBar(title: const Text('Chi tiết thông báo')),
      body: SafeArea(
        child: CustomerContentBox(
          maxWidth: 640,
          child: ListenableBuilder(
            listenable: widget.hub.account,
            builder: (context, _) {
              final purchase = _purchase();
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    key: const ValueKey('notification-detail'),
                    elevation: 0,
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            note.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            mainTime(note.createdAt),
                            style: const TextStyle(color: AppColors.outline),
                          ),
                          if (note.message.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(note.message),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (purchase != null)
                    Card(
                      key: const ValueKey('notification-detail-purchase'),
                      elevation: 0,
                      color: Colors.white,
                      child: ListTile(
                        minVerticalPadding: 10,
                        leading: const Icon(
                          Icons.receipt_long_outlined,
                          color: AppColors.primary,
                        ),
                        title: Text(
                          '${purchase.code} · ${purchase.branchName}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${mainTime(purchase.date)}\n${purchase.summary}',
                        ),
                        isThreeLine: true,
                        trailing: Text(
                          formatVnd(purchase.total),
                          style: const TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else if (note.orderCode != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Đơn ${note.orderCode} chưa có trong lịch sử mua hàng (có thể chưa kịp cập nhật).',
                        key: const ValueKey('notification-detail-no-purchase'),
                        style: const TextStyle(color: AppColors.outline),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('notification-detail-history'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CustomerHistoryScreen(hub: widget.hub),
                      ),
                    ),
                    icon: const Icon(Icons.history),
                    label: const Text('Xem lịch sử đơn hàng'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
