import 'package:flutter/material.dart';
import '../../models/cashier_dashboard_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'cashier_dashboard_card.dart';

class CashierPaymentSummary extends StatelessWidget {
  const CashierPaymentSummary({
    required this.data,
    required this.period,
    this.error,
    super.key,
  });
  final CashierCollections? data;
  final CashierPeriod period;
  final String? error;
  @override
  Widget build(BuildContext context) => CashierDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Khoản thu đã xác nhận · Chi nhánh',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          period.label,
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          data == null ? 'Chưa có số liệu xác minh' : formatVnd(data!.total),
          style: const TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 32,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
        if (error != null)
          Text(error!, style: const TextStyle(color: AppColors.error)),
        const SizedBox(height: 12),
        if (data case final value?) ...[
          LayoutBuilder(
            builder: (context, box) => Wrap(
              spacing: 16,
              runSpacing: 14,
              children: [
                for (final entry in [
                  CashierMetric(
                    'Cash · Chi nhánh',
                    formatVnd(value.cash),
                    icon: Icons.payments_outlined,
                  ),
                  CashierMetric(
                    'QR · Chi nhánh',
                    formatVnd(value.qr),
                    icon: Icons.qr_code,
                  ),
                  if (value.other > 0)
                    CashierMetric(
                      'Phương thức khác',
                      formatVnd(value.other),
                      icon: Icons.credit_card,
                    ),
                ])
                  SizedBox(width: (box.maxWidth - 16) / 2, child: entry),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${value.count} giao dịch đã xác nhận · Không phải lợi nhuận',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    ),
  );
}
