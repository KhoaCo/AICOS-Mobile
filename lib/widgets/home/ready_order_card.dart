import 'package:flutter/material.dart';

import '../../models/home_dashboard_data.dart';
import '../../theme/app_theme.dart';

class ReadyOrderCard extends StatelessWidget {
  const ReadyOrderCard({
    required this.order,
    required this.onViewDetails,
    super.key,
  });

  final ReadyOrder order;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.tertiary, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 5)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.tertiary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.soup_kitchen, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        const _ReadyBadge(
                          label: 'BAR ĐÃ HOÀN THÀNH',
                          strong: true,
                        ),
                        _ReadyBadge(
                          label: order.billPrinted
                              ? 'Bill đã in thành công'
                              : 'Bill chưa in',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Bàn ${order.tableCode} · Món đã xong, sẵn sàng nhận tại Bar.',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 15,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer.withValues(alpha: .7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 5,
              children: [
                _Fact(label: 'Mã bàn', value: order.tableCode),
                _Fact(label: 'Đơn', value: order.orderCode),
                _Fact(
                  label: 'Món',
                  value: '${order.quantity} ${order.itemName}',
                  highlighted: true,
                ),
                _Fact(label: 'Vị trí', value: order.pickupLocation),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              onPressed: onViewDetails,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.tertiary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.visibility_outlined, size: 20),
              label: const Text(
                'Xem chi tiết món',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadyBadge extends StatelessWidget {
  const _ReadyBadge({required this.label, this.strong = false});
  final String label;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.tertiaryFixed.withValues(alpha: strong ? .45 : .65),
        borderRadius: BorderRadius.circular(strong ? 4 : 999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.tertiary,
          fontSize: 10,
          fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    required this.value,
    this.highlighted = false,
  });
  final String label;
  final String value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w400),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: highlighted ? AppColors.tertiary : AppColors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      style: const TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
    );
  }
}
