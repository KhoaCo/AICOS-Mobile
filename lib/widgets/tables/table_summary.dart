import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../repositories/table_repository.dart';
import '../../theme/app_theme.dart';

class TableSummary extends StatelessWidget {
  const TableSummary({required this.repository, super.key});

  final TableMapRepository repository;

  @override
  Widget build(BuildContext context) {
    final occupied = repository.tables.where(
      (table) => table.status == TableStatus.occupied,
    );
    final guests = occupied.fold<int>(
      0,
      (sum, table) => sum + table.guestCount,
    );
    return Row(
      children: [
        const Icon(
          Icons.analytics_outlined,
          color: AppColors.primary,
          size: 17,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: 'Đang phục vụ: ',
              children: [
                TextSpan(
                  text:
                      '${occupied.length} bàn${guests > 0 ? ' / $guests khách' : ''}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ),
        Text(
          'Trống ${repository.countByStatus(TableStatus.vacant)} · Dọn ${repository.countByStatus(TableStatus.cleaning)}',
          style: const TextStyle(color: AppColors.outline, fontSize: 9),
        ),
      ],
    );
  }
}
