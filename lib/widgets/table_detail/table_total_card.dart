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
    this.subtotalOverride,
    this.discountOverride,
    this.note,
    super.key,
  });

  final TableModel table;
  final bool canManagePayments;
  final bool backendReadOnly;
  final int? totalOverride, dueOverride;
  final int? subtotalOverride, discountOverride;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final itemCount = table.orders
        .where((order) => !order.isCancelled)
        .fold<int>(0, (total, order) => total + order.itemCount);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 4)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tổng phiên bàn',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const Divider(height: 22, color: AppColors.outlineVariant),
          _TotalRow(label: 'Tổng món', value: '$itemCount'),
          const SizedBox(height: 12),
          _TotalRow(label: 'Tạm tính', value: _optionalMoney(subtotalOverride)),
          const SizedBox(height: 12),
          _TotalRow(label: 'Giảm giá', value: _optionalMoney(discountOverride)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: _TotalRow(
              label: 'Tổng thanh toán',
              value: _optionalMoney(
                backendReadOnly
                    ? totalOverride
                    : totalOverride ?? table.totalAmount,
              ),
              emphasized: true,
            ),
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
                          ? 'Tổng hợp từ Ordering: tạm tính là tổng giá các món, giảm giá là phần chênh với tổng thanh toán. Hóa đơn thanh toán chính thức do Thu ngân phát hành.'
                          : canManagePayments
                          ? 'Thu ngân phát hành/in bill, ghi nhận thanh toán và đóng bill. Mỗi trạng thái chỉ đổi sau khi hệ thống xác nhận.'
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
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: emphasized ? AppColors.error : AppColors.primary,
              fontFamily: 'SpaceGrotesk',
              fontSize: emphasized ? 17 : 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

String _optionalMoney(int? value) =>
    value == null ? 'Chưa có dữ liệu' : _formatCurrency(value);

String _formatCurrency(int value) {
  final digits = value.toString();
  final result = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) result.write('.');
    result.write(digits[index]);
  }
  return '$resultđ';
}
