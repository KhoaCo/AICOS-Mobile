import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class TableTotalCard extends StatelessWidget {
  const TableTotalCard({
    required this.table,
    required this.canManagePayments,
    this.backendReadOnly = false,
    this.totalOverride,
    this.dueOverride,
    this.note,
    super.key,
  });

  final TableModel table;
  final bool canManagePayments;
  final bool backendReadOnly;
  final int? totalOverride, dueOverride;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final itemCount = table.orders.fold<int>(
      0,
      (total, order) => total + order.itemCount,
    );
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 4)],
      ),
      child: Column(
        children: [
          _TotalRow(
            label: backendReadOnly
                ? 'Tổng Ordering (${table.orders.length} lượt · $itemCount món)'
                : 'Tổng tiền (${table.orders.length} lượt · $itemCount món)',
            value: _formatCurrency(totalOverride ?? table.totalAmount),
          ),
          if (!backendReadOnly || dueOverride != null) ...[
            const SizedBox(height: 8),
            _TotalRow(
              label: 'Còn chưa thanh toán',
              value: _formatCurrency(dueOverride ?? table.unpaidAmount),
              emphasized: true,
            ),
          ],
          const Divider(height: 19, color: AppColors.outlineVariant),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.point_of_sale_outlined,
                color: AppColors.secondary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  note ??
                      (backendReadOnly
                          ? 'Đang hiển thị tổng tiền từ Ordering. Trạng thái bill và thanh toán sẽ được bổ sung từ Billing API.'
                          : canManagePayments
                          ? 'Thu ngân phát hành/in bill, ghi nhận thanh toán và đóng bill. Mỗi trạng thái chỉ đổi sau khi Backend xác nhận.'
                          : 'Nhân viên phục vụ gửi yêu cầu thanh toán; Thu ngân xác nhận tiền và đóng bill.'),
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 9,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: emphasized
                  ? AppColors.onSurface
                  : AppColors.onSurfaceVariant,
              fontSize: emphasized ? 13 : 11,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: emphasized ? AppColors.error : AppColors.primary,
            fontFamily: 'SpaceGrotesk',
            fontSize: emphasized ? 17 : 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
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
