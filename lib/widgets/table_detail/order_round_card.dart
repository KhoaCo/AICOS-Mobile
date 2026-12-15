import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'order_item_tile.dart';

enum OrderRoundAction { viewDetails, editItems, cancelItems, cancelOrder }

class OrderRoundCard extends StatelessWidget {
  const OrderRoundCard({
    required this.index,
    required this.order,
    required this.onAction,
    this.readOnly = false,
    this.allowCancellationReview = false,
    this.allowLineCancellation = false,
    this.expanded = true,
    this.onToggle,
    this.footer,
    super.key,
  });

  final int index;
  final TableOrderRound order;
  final ValueChanged<OrderRoundAction> onAction;
  final bool readOnly;
  final bool allowCancellationReview;
  final bool allowLineCancellation;
  final bool expanded;
  final VoidCallback? onToggle;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final isCompleted = order.barStatus == BarOrderStatus.completed;
    final isCancelled = order.isCancelled;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCancelled
              ? AppColors.error.withValues(alpha: .35)
              : isCompleted
              ? AppColors.outlineVariant.withValues(alpha: .45)
              : AppColors.secondaryContainer,
        ),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 4)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isCancelled
                      ? AppColors.errorContainer
                      : isCompleted
                      ? AppColors.tertiaryFixed
                      : AppColors.secondaryFixed,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Icon(
                  Icons.assignment_outlined,
                  color: AppColors.primary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Đơn ${order.code}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${order.orderedAt} · ${order.itemCount} món',
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 10,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              if (onToggle != null)
                IconButton(
                  tooltip: expanded
                      ? 'Thu gọn lượt ${index + 1}'
                      : 'Mở rộng lượt ${index + 1}',
                  visualDensity: VisualDensity.compact,
                  onPressed: onToggle,
                  icon: Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 19,
                  ),
                ),
              if (isCancelled && !order.cancellationPending) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'ĐÃ HỦY',
                    style: TextStyle(
                      color: AppColors.error,
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
              ],
              PopupMenuButton<OrderRoundAction>(
                tooltip: 'Thao tác lượt ${index + 1}',
                padding: EdgeInsets.zero,
                iconSize: 19,
                icon: const Icon(Icons.more_vert),
                onSelected: onAction,
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: OrderRoundAction.viewDetails,
                    child: _MenuLabel(
                      icon: Icons.visibility_outlined,
                      label: 'Xem chi tiết',
                    ),
                  ),
                  PopupMenuItem(
                    value: OrderRoundAction.editItems,
                    enabled:
                        !readOnly &&
                        order.itemChangeMode != OrderChangeMode.locked,
                    child: _MenuLabel(
                      icon: Icons.edit_note_outlined,
                      label: readOnly
                          ? 'Sửa món · hệ thống chưa hỗ trợ'
                          : _editLabel(order.itemChangeMode),
                    ),
                  ),
                  PopupMenuItem(
                    value: OrderRoundAction.cancelItems,
                    enabled:
                        allowLineCancellation ||
                        (!readOnly &&
                            order.itemChangeMode != OrderChangeMode.locked),
                    child: _MenuLabel(
                      icon: Icons.remove_circle_outline,
                      label: allowLineCancellation
                          ? 'Hủy bớt món (Bar chưa nhận)'
                          : readOnly
                          ? 'Hủy món · hệ thống chưa hỗ trợ'
                          : _cancelItemLabel(order.itemChangeMode),
                      destructive: true,
                    ),
                  ),
                  PopupMenuItem(
                    value: OrderRoundAction.cancelOrder,
                    enabled:
                        allowCancellationReview ||
                        (!readOnly &&
                            order.cancelOrderMode != OrderChangeMode.locked),
                    child: _MenuLabel(
                      icon: Icons.cancel_outlined,
                      label: allowCancellationReview
                          ? 'Hủy / kiểm tra hủy đơn'
                          : readOnly
                          ? 'Hủy order · Chưa có luồng an toàn'
                          : _cancelOrderLabel(order),
                      destructive: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (order.cancellationPending)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Đang xác minh hủy với Bar · Chưa hoàn tất',
                style: TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (order.orderedBy != null) ...[
            Text(
              'Người gọi: ${order.orderedBy}',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
          ],
          _StatusGroups(order: order, showBillingStatus: !readOnly),
          if (order.sourceLabel != null || order.servingLabel != null) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (order.sourceLabel != null)
                  Text(
                    'Nguồn: ${order.sourceLabel}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                if (order.servingLabel != null)
                  Text(
                    'Phục vụ: ${order.servingLabel}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ],
          if (expanded) ...[
            const Divider(height: 17, color: AppColors.outlineVariant),
            if (order.items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '${order.itemCount} món · Chi tiết món đang chờ dữ liệu',
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 11,
                  ),
                ),
              )
            else
              for (
                var itemIndex = 0;
                itemIndex < order.items.length;
                itemIndex++
              ) ...[
                if (itemIndex > 0) const SizedBox(height: 8),
                OrderItemTile(
                  item: order.items[itemIndex],
                  lineNumber: itemIndex + 1,
                ),
              ],
          ],
          ?footer,
          const SizedBox(height: 9),
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            overflowSpacing: 6,
            children: [
              Text(
                '${order.itemCount} món',
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
              Text(
                _formatCurrency(order.amount),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _editLabel(OrderChangeMode mode) => switch (mode) {
    OrderChangeMode.direct => 'Sửa món',
    OrderChangeMode.requestBar => 'Yêu cầu sửa món',
    OrderChangeMode.requiresApproval => 'Yêu cầu sửa món (cần duyệt)',
    OrderChangeMode.permissionOnly => 'Điều chỉnh món theo quyền',
    OrderChangeMode.locked => 'Sửa món (đã khóa)',
  };

  static String _cancelItemLabel(OrderChangeMode mode) => switch (mode) {
    OrderChangeMode.direct => 'Hủy món',
    OrderChangeMode.requestBar => 'Yêu cầu hủy món',
    OrderChangeMode.requiresApproval => 'Yêu cầu hủy món (cần duyệt)',
    OrderChangeMode.permissionOnly => 'Điều chỉnh/hủy theo quyền',
    OrderChangeMode.locked => 'Hủy món (đã khóa)',
  };

  static String _cancelOrderLabel(TableOrderRound order) {
    if (order.cancelOrderMode == OrderChangeMode.locked) {
      return order.isPaymentLocked
          ? 'Hủy order (đã thanh toán)'
          : 'Hủy order (đã hoàn thành)';
    }
    return switch (order.cancelOrderMode) {
      OrderChangeMode.direct => 'Hủy order',
      OrderChangeMode.requestBar => 'Yêu cầu hủy order',
      OrderChangeMode.requiresApproval => 'Yêu cầu hủy order (cần duyệt)',
      OrderChangeMode.permissionOnly || OrderChangeMode.locked => 'Hủy order',
    };
  }
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel({
    required this.icon,
    required this.label,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.error : AppColors.onSurface;
    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 10),
        Flexible(
          child: Text(label, style: TextStyle(color: color, fontSize: 12)),
        ),
      ],
    );
  }
}

class _StatusGroups extends StatelessWidget {
  const _StatusGroups({required this.order, required this.showBillingStatus});

  final TableOrderRound order;
  final bool showBillingStatus;

  @override
  Widget build(BuildContext context) {
    final bill = order.bill;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (order.fullyServed)
          _StatusBadge(
            label: 'Phục vụ',
            value: 'Đã phục vụ',
            color: AppColors.tertiary,
          ),
        _StatusBadge(
          label: 'Bar',
          value: order.barStatus.label,
          color: _barColor(order.barStatus),
        ),
        if (showBillingStatus) ...[
          _StatusBadge(
            label: 'In bill',
            value: (bill?.printStatus ?? BillPrintStatus.notIssued).label,
            color: _printColor(bill?.printStatus ?? BillPrintStatus.notIssued),
          ),
          _StatusBadge(
            label: 'Thanh toán',
            value: (bill?.paymentStatus ?? PaymentStatus.unpaid).label,
            color: _paymentColor(bill?.paymentStatus ?? PaymentStatus.unpaid),
          ),
        ],
      ],
    );
  }

  static Color _barColor(BarOrderStatus status) => switch (status) {
    BarOrderStatus.waiting => AppColors.outline,
    BarOrderStatus.preparing => AppColors.secondary,
    BarOrderStatus.completed => AppColors.tertiary,
  };

  static Color _printColor(BillPrintStatus status) => switch (status) {
    BillPrintStatus.notIssued => AppColors.outline,
    BillPrintStatus.printing => AppColors.secondary,
    BillPrintStatus.succeeded => AppColors.tertiary,
    BillPrintStatus.failed => AppColors.error,
  };

  static Color _paymentColor(PaymentStatus status) => switch (status) {
    PaymentStatus.unpaid => AppColors.error,
    PaymentStatus.awaitingConfirmation => AppColors.secondary,
    PaymentStatus.paid || PaymentStatus.closed => AppColors.tertiary,
  };
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        style: const TextStyle(fontSize: 9),
      ),
    );
  }
}

String _formatCurrency(int value) {
  final digits = value.toString();
  final result = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) result.write('.');
    result.write(digits[index]);
  }
  return '$resultđ';
}
