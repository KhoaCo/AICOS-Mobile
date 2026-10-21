import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../models/takeaway_order.dart';
import '../../theme/app_theme.dart';

class TakeawayOrderCard extends StatelessWidget {
  const TakeawayOrderCard({
    required this.order,
    required this.onView,
    super.key,
  });

  final TakeawayOrder order;
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(order.barStatus);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: .3)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: .12),
                child: Icon(
                  Icons.takeout_dining_outlined,
                  color: color,
                  size: 19,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.code,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${order.customerName} · Mã nhận ${order.pickupCode}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusBadge(status: order.barStatus, color: color),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            order.items.join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, height: 1.35),
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              const Icon(Icons.schedule, size: 14, color: AppColors.outline),
              const SizedBox(width: 4),
              Text(
                '${order.orderedAt} · ${order.itemCount} món',
                style: const TextStyle(color: AppColors.outline, fontSize: 10),
              ),
              const Spacer(),
              Text(
                _money(order.totalAmount),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: double.infinity,
            height: 32,
            child: OutlinedButton.icon(
              onPressed: onView,
              icon: const Icon(Icons.receipt_long_outlined, size: 14),
              label: const Text(
                'Xem chi tiết đơn',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Color _statusColor(BarOrderStatus status) => switch (status) {
    BarOrderStatus.waiting => AppColors.secondary,
    BarOrderStatus.preparing => const Color(0xFFB86B21),
    BarOrderStatus.completed => AppColors.tertiary,
  };
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.color});

  final BarOrderStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      switch (status) {
        BarOrderStatus.waiting => 'CHỜ BAR',
        BarOrderStatus.preparing => 'ĐANG PHA',
        BarOrderStatus.completed => 'SẴN SÀNG',
      },
      style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w700),
    ),
  );
}

String _money(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
