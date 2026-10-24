import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'responsive_two_column_wrap.dart';

class OperationsSection extends StatelessWidget {
  const OperationsSection({
    required this.pendingSupportCount,
    required this.completedItemCount,
    required this.completedOrderCount,
    required this.newGuestTableCount,
    required this.occupiedTableCount,
    required this.totalTableCount,
    this.showSupportMetrics = true,
    this.showReadyMetrics = true,
    super.key,
  });

  final int pendingSupportCount;
  final int completedItemCount;
  final int completedOrderCount;
  final int newGuestTableCount;
  final int occupiedTableCount;
  final int totalTableCount;
  final bool showSupportMetrics;
  final bool showReadyMetrics;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      if (showReadyMetrics)
        (
          'Món đã xong',
          '$completedItemCount'.padLeft(2, '0'),
          'món',
          '$completedOrderCount order đã pha xong',
          Icons.room_service_outlined,
          AppColors.tertiary,
        ),
      if (showSupportMetrics)
        (
          'Yêu cầu hỗ trợ',
          '$pendingSupportCount'.padLeft(2, '0'),
          'bàn',
          pendingSupportCount == 0 ? 'Đã xử lý hết' : 'Khách đang gọi',
          Icons.pan_tool_outlined,
          AppColors.secondary,
        ),
      (
        'Khách mới chờ',
        '$newGuestTableCount'.padLeft(2, '0'),
        'bàn',
        'Vừa vào, cần xếp bàn',
        Icons.person_add_alt,
        AppColors.primary,
      ),
      (
        'Bàn có khách',
        '$occupiedTableCount',
        '/ $totalTableCount bàn',
        totalTableCount == 0
            ? 'Chưa có dữ liệu bàn'
            : '${(occupiedTableCount / totalTableCount * 100).round()}% công suất',
        Icons.groups_outlined,
        AppColors.onSurfaceVariant,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.query_stats, size: 20, color: AppColors.primary),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Vận hành thời gian thực',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            CircleAvatar(radius: 4, backgroundColor: AppColors.tertiary),
            SizedBox(width: 5),
            Text(
              'Trực tiếp',
              style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ResponsiveTwoColumnWrap(
          children: metrics
              .map(
                (metric) => _MetricCard(
                  title: metric.$1,
                  value: metric.$2,
                  unit: metric.$3,
                  note: metric.$4,
                  icon: metric.$5,
                  color: metric.$6,
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.unit,
    required this.note,
    required this.icon,
    required this.color,
  });
  final String title;
  final String value;
  final String unit;
  final String note;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 118),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: .1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
              CircleAvatar(
                radius: 16,
                backgroundColor: color.withValues(alpha: .12),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    color: color,
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: ' $unit',
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            style: const TextStyle(fontFamily: 'SpaceGrotesk'),
          ),
          Text(
            note,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
