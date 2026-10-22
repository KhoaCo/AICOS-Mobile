import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class OrderChangeNotice extends StatelessWidget {
  const OrderChangeNotice({required this.pendingCount, super.key});

  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    if (pendingCount == 0) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.secondaryContainer),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.pending_actions,
            color: AppColors.secondary,
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$pendingCount yêu cầu sửa/hủy đang chờ Bar hoặc Quản lý xử lý. Xem lịch sử trong chi tiết order.',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
