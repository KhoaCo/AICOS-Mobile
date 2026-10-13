import 'package:flutter/material.dart';

import '../../models/home_dashboard_data.dart';
import '../../theme/app_theme.dart';

class BarOrdersSection extends StatelessWidget {
  const BarOrdersSection({
    required this.orders,
    required this.onView,
    super.key,
  });

  final List<BarOrder> orders;
  final ValueChanged<BarOrder> onView;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.coffee_maker_outlined,
              color: AppColors.secondary,
              size: 20,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Theo dõi order tại Bar',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${orders.length} đơn',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ...orders.map(
          (order) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: () => onView(order),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.outlineVariant.withValues(alpha: .45),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 19,
                        backgroundColor: order.isPreparing
                            ? AppColors.primary.withValues(alpha: .1)
                            : AppColors.secondaryFixed.withValues(alpha: .6),
                        child: Icon(
                          order.isPreparing
                              ? Icons.blender_outlined
                              : Icons.hourglass_empty,
                          size: 20,
                          color: order.isPreparing
                              ? AppColors.primary
                              : AppColors.secondary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Bàn ${order.tableCode}',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  order.orderCode,
                                  style: const TextStyle(
                                    color: AppColors.onSurfaceVariant,
                                    fontFamily: 'SpaceGrotesk',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: order.isPreparing
                                        ? AppColors.primary.withValues(
                                            alpha: .1,
                                          )
                                        : AppColors.secondaryFixed.withValues(
                                            alpha: .55,
                                          ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    order.status,
                                    style: TextStyle(
                                      color: order.isPreparing
                                          ? AppColors.primary
                                          : AppColors.secondary,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              order.summary,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Column(
                        children: [
                          Text(
                            order.timeLabel,
                            style: const TextStyle(
                              color: AppColors.outline,
                              fontSize: 9,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Icon(
                            Icons.visibility_outlined,
                            color: AppColors.primary,
                            size: 19,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
