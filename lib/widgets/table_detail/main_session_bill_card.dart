import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Authoritative Ordering session totals, never a fabricated Payments Bill.
class MainSessionBillCard extends StatelessWidget {
  const MainSessionBillCard({
    required this.sessionId,
    required this.total,
    required this.paid,
    required this.due,
    this.showPaymentActions = true,
    super.key,
  });
  final String? sessionId;
  final int? total, paid, due;
  final bool showPaymentActions;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 5)],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tổng hợp thanh toán',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final row in {
          'Tổng tiền': total,
          'Đã thanh toán': paid,
          'Còn phải thu': due,
        }.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(row.key, style: const TextStyle(fontSize: 12)),
                ),
                Text(
                  _money(row.value),
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 6),
        Text(
          sessionId == null
              ? 'Bàn chưa có phiên đang hoạt động.'
              : 'Tổng hợp các lượt của phiên. Chưa thể xác minh mã và trạng thái hóa đơn thanh toán.',
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        if (sessionId != null && showPaymentActions) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              const OutlinedButton(onPressed: null, child: Text('Tiền mặt')),
              const OutlinedButton(
                onPressed: null,
                child: Text('Thanh toán QR'),
              ),
            ],
          ),
          const Text(
            'Thanh toán theo phiên chưa khả dụng. Không thu riêng từng lượt tại bàn.',
            style: TextStyle(fontSize: 10, color: AppColors.outline),
          ),
        ],
      ],
    ),
  );

  static String _money(int? value) => value == null
      ? 'Chưa có dữ liệu'
      : '${value.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
}
