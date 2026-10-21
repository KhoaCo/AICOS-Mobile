import 'package:flutter/material.dart';

import '../../models/qr_order_request.dart';
import '../../theme/app_theme.dart';

class QrOrdersSection extends StatelessWidget {
  const QrOrdersSection({
    required this.orders,
    required this.onView,
    required this.onAccept,
    required this.onViewAll,
    super.key,
  });

  final List<QrOrderRequest> orders;
  final ValueChanged<QrOrderRequest> onView;
  final ValueChanged<int> onAccept;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final pendingCount = orders
        .where((order) => order.status == QrOrderStatus.pendingReview)
        .length;
    if (orders.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.qr_code_2, color: AppColors.primary, size: 21),
            const SizedBox(width: 7),
            const Expanded(
              child: Text(
                'Đơn QR mới',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            _CountBadge(count: pendingCount),
          ],
        ),
        const SizedBox(height: 8),
        ...List.generate(orders.length > 2 ? 2 : orders.length, (index) {
          final order = orders[index];
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == orders.length - 1 ? 0 : 8,
            ),
            child: QrOrderCard(
              order: order,
              onView: () => onView(order),
              onAccept: () => onAccept(index),
            ),
          );
        }),
        if (orders.length > 2)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onViewAll,
              icon: const Icon(Icons.list_alt_outlined, size: 18),
              label: Text('Xem tất cả (${orders.length})'),
            ),
          ),
      ],
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.secondaryFixed,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      '$count chờ xác nhận',
      style: const TextStyle(
        color: AppColors.onSecondaryContainer,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class QrOrderCard extends StatelessWidget {
  const QrOrderCard({
    required this.order,
    required this.onView,
    required this.onAccept,
    super.key,
  });

  final QrOrderRequest order;
  final VoidCallback onView;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final accepted = order.status == QrOrderStatus.accepted;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accepted
              ? AppColors.outlineVariant
              : AppColors.secondary.withValues(alpha: .55),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Tag(label: order.tableCode),
              const _Tag(label: 'KHÁCH ORDER QUA QR', highlighted: true),
              Text(
                '· ${order.timeLabel}',
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${order.code} · ${order.itemCount} món',
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            order.items
                .map((item) => '${item.quantity}× ${item.name}')
                .join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) => _QrOrderActions(
              total: _formatCurrency(order.total),
              accepted: accepted,
              compact: constraints.maxWidth < 340,
              onView: onView,
              onAccept: onAccept,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatCurrency(int value) {
    final digits = value.toString();
    final result = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) result.write('.');
      result.write(digits[index]);
    }
    return '$resultđ';
  }
}

class _QrOrderActions extends StatelessWidget {
  const _QrOrderActions({
    required this.total,
    required this.accepted,
    required this.compact,
    required this.onView,
    required this.onAccept,
  });

  final String total;
  final bool accepted;
  final bool compact;
  final VoidCallback onView;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final totalWidget = Text(
      total,
      style: const TextStyle(
        color: AppColors.primary,
        fontFamily: 'SpaceGrotesk',
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
    final buttons = Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: onView,
            child: const Text('Xem đơn'),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: FilledButton(
            onPressed: accepted ? null : onAccept,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(accepted ? 'Đã tiếp nhận' : 'Tiếp nhận'),
            ),
          ),
        ),
      ],
    );

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [totalWidget, const SizedBox(height: 8), buttons],
      );
    }
    return Row(
      children: [
        totalWidget,
        const SizedBox(width: 12),
        Expanded(child: buttons),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: highlighted
          ? AppColors.secondaryFixed
          : AppColors.primary.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: highlighted ? AppColors.onSecondaryContainer : AppColors.primary,
        fontFamily: highlighted ? null : 'SpaceGrotesk',
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
