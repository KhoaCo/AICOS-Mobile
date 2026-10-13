import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class TableTotalCard extends StatelessWidget {
  const TableTotalCard({required this.table, super.key});

  final TableModel table;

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
            label: 'Tổng tiền (${table.orders.length} lượt · $itemCount món)',
            value: _formatCurrency(table.totalAmount),
          ),
          const SizedBox(height: 8),
          _TotalRow(
            label: 'Còn chưa thanh toán',
            value: _formatCurrency(table.unpaidAmount),
            emphasized: true,
          ),
          const Divider(height: 19, color: AppColors.outlineVariant),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.visibility_outlined,
                color: AppColors.secondary,
                size: 16,
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Nhân viên phục vụ chỉ được xem trạng thái thanh toán. Chỉ Thu ngân được xác nhận thanh toán và đóng bill.',
                  style: TextStyle(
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
