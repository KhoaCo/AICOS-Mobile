import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/order_status_widgets.dart';

/// Order detail: status timeline (live), lines with snapshot prices, total. Prices never follow the current menu.
class CustomerOrderDetailScreen extends StatelessWidget {
  const CustomerOrderDetailScreen({
    required this.hub,
    required this.orderId,
    super.key,
  });
  final CustomerHub hub;
  final String orderId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: hub.orders,
    builder: (context, _) {
      final order = hub.orders.orderById(orderId);
      return Scaffold(
        appBar: AppBar(title: Text(order == null ? 'Đơn hàng' : order.code)),
        body: SafeArea(
          child: order == null
              ? const CustomerEmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: 'Không tìm thấy đơn',
                  message: 'Đơn này không còn thuộc phiên bàn hiện tại.',
                )
              : CustomerContentBox(
                  maxWidth: 640,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Lượt gọi món ${order.round} · ${mainTime(order.createdAt)}',
                              style: const TextStyle(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          OrderStatusChip(status: order.status),
                        ],
                      ),
                      const SizedBox(height: 16),
                      OrderTimeline(order: order),
                      const Divider(height: 28),
                      for (final line in order.lines) _Line(line: line),
                      if (order.note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Ghi chú đơn: ${order.note}',
                            key: const ValueKey('order-note'),
                            style: const TextStyle(
                              color: AppColors.onSurfaceVariant,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      const Divider(height: 20),
                      if (order.discount > 0) ...[
                        Row(
                          children: [
                            const Expanded(child: Text('Tạm tính')),
                            Text(formatVnd(order.subtotal)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                order.promotionCode?.isNotEmpty ?? false
                                    ? 'Voucher ${order.promotionCode}'
                                    : 'Voucher',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            Text(
                              '-${formatVnd(order.discount)}',
                              key: const ValueKey('order-discount'),
                              style: const TextStyle(color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Tổng lượt này',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            formatVnd(order.total),
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontFamily: 'SpaceGrotesk',
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Giá là giá tại thời điểm đặt, không đổi khi thực đơn thay đổi.',
                        style: TextStyle(
                          color: AppColors.outline,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryFixed.withValues(alpha: .6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline, size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Khi muốn thanh toán, vui lòng báo nhân viên tại quán.',
                                style: TextStyle(fontSize: 13, height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      );
    },
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.line});
  final GuestOrderLine line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${line.quantity}x',
          style: const TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (line.optionLabels.isNotEmpty)
                Text(
                  line.optionLabels.join(' · '),
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              if (line.note.isNotEmpty)
                Text(
                  'Ghi chú: ${line.note}',
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          formatVnd(line.total),
          style: const TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
