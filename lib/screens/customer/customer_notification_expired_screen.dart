import 'package:flutter/material.dart';

import '../../widgets/customer/customer_state_views.dart';

/// Safe landing for a notification whose target is gone (other or closed session, missing order).
class CustomerNotificationExpiredScreen extends StatelessWidget {
  const CustomerNotificationExpiredScreen({
    required this.reason,
    required this.onGoOrders,
    super.key,
  });
  final String reason;
  final VoidCallback onGoOrders;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Thông báo')),
    body: SafeArea(
      child: CustomerEmptyView(
        icon: Icons.history_toggle_off,
        title: 'Thông báo không còn hiệu lực',
        message: '$reason Bạn có thể xem các đơn hiện tại của bàn.',
        actionLabel: 'Xem đơn hàng',
        onAction: () {
          Navigator.of(context).pop();
          onGoOrders();
        },
      ),
    ),
  );
}
