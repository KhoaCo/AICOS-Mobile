import 'package:flutter/material.dart';

import '../../models/home_dashboard_data.dart';
import '../../theme/app_theme.dart';

class ReadyOrderDetailSheet extends StatelessWidget {
  const ReadyOrderDetailSheet({required this.order, super.key});
  final ReadyOrder order;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Chi tiết món đã hoàn thành',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            _DetailRow(label: 'Mã bàn', value: order.tableCode),
            _DetailRow(label: 'Mã order', value: order.orderCode),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _DetailRow(label: 'Món', value: order.itemName),
                  _DetailRow(label: 'Số lượng', value: '${order.quantity}'),
                  _DetailRow(label: 'Ghi chú món', value: order.note),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _DetailRow(label: 'Vị trí nhận món', value: order.pickupLocation),
            _DetailRow(
              label: 'In bill',
              value: order.billPrinted ? 'Đã in thành công' : 'Chưa in',
            ),
            _DetailRow(
              label: 'Thanh toán',
              value: order.paymentStatus,
              warning: true,
            ),
            _DetailRow(
              label: 'Tổng tiền',
              value: _formatCurrency(order.total),
              strong: true,
            ),
            const SizedBox(height: 8),
            const Text(
              'Bill đã in không đồng nghĩa với đã thanh toán. Chỉ thu ngân có quyền xác nhận thanh toán và xuống bill.',
              style: TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatCurrency(int value) {
    final digits = value.toString();
    final result = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) result.write('.');
      result.write(digits[i]);
    }
    return '$result ₫';
  }
}

class BarOrderDetailSheet extends StatelessWidget {
  const BarOrderDetailSheet({required this.order, super.key});
  final BarOrder order;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Order ${order.orderCode}',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            _DetailRow(label: 'Bàn', value: order.tableCode),
            _DetailRow(label: 'Món', value: order.summary),
            _DetailRow(
              label: 'Trạng thái Bar',
              value: order.status,
              strong: true,
            ),
            const SizedBox(height: 8),
            const Text(
              'Khu vực này chỉ dùng để theo dõi. Nhân viên phục vụ không thể chuyển trạng thái hoàn thành.',
              style: TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.strong = false,
    this.warning = false,
  });
  final String label;
  final String value;
  final bool strong;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: warning ? AppColors.secondary : AppColors.onSurface,
                fontSize: 13,
                fontWeight: strong || warning
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
