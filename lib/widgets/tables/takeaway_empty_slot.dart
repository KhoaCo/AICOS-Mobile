import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TakeawayEmptySlot extends StatelessWidget {
  const TakeawayEmptySlot({
    required this.number,
    required this.onCreate,
    this.loading = false,
    super.key,
  });
  final int number;
  final VoidCallback? onCreate;
  final bool loading;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.tertiary.withValues(alpha: .07),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      key: ValueKey('takeaway-empty-$number'),
      borderRadius: BorderRadius.circular(12),
      onTap: onCreate,
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.tertiary.withValues(alpha: .3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MV${number.toString().padLeft(2, '0')}',
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.tertiary,
              ),
            ),
            const Spacer(),
            Text(
              loading
                  ? 'Đang tải…'
                  : onCreate == null
                  ? 'Chưa sẵn sàng'
                  : 'Trống',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              '+ Tạo đơn',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.tertiary,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
