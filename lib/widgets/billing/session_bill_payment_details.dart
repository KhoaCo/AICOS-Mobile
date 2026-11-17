import 'package:flutter/material.dart';

import '../../models/session_bill_view.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

class SessionBillPaymentDetails extends StatelessWidget {
  const SessionBillPaymentDetails({
    required this.amounts,
    required this.quantity,
    this.showCollected = false,
    super.key,
  });
  final SessionBillAmounts amounts;
  final int quantity;
  final bool showCollected;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: AppColors.surfaceContainerLowest,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          for (final row in {
            'Tạm tính ($quantity món)': amounts.subtotal,
            'Giảm giá': amounts.discount,
            'Thuế': amounts.tax,
            'Phí dịch vụ': amounts.serviceFee,
          }.entries) ...[
            _MoneyRow(label: row.key, value: row.value),
            const Divider(height: 16, color: AppColors.outlineVariant),
          ],
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryFixed.withValues(alpha: .45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: _MoneyRow(
              label: 'Tổng thanh toán',
              value: amounts.total,
              emphasized: true,
            ),
          ),
          if (showCollected) ...[
            const SizedBox(height: 12),
            _MoneyRow(label: 'Đã thanh toán', value: amounts.paid),
            const SizedBox(height: 8),
            _MoneyRow(label: 'Còn phải thu', value: amounts.due),
          ],
        ],
      ),
    ),
  );
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });
  final String label;
  final int? value;
  final bool emphasized;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            fontSize: emphasized ? 14 : 12,
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          formatVnd(value),
          textAlign: TextAlign.right,
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: emphasized ? 17 : 13,
            color: emphasized ? AppColors.primary : AppColors.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}
