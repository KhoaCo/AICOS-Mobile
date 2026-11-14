import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Opens receipt previews and checkout; printer transport is handled separately.
class SessionBillActionBar extends StatelessWidget {
  const SessionBillActionBar({
    required this.onEstimatePreview,
    this.onPay,
    this.onInvoice,
    this.paid = false,
    super.key,
  });
  final VoidCallback? onEstimatePreview;
  final VoidCallback? onPay, onInvoice;
  final bool paid;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      color: AppColors.surface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _Action(
              icon: Icons.print_outlined,
              label: 'In bill tạm tính',
              hint: 'Xem trước tạm tính, chưa gửi máy in',
              onPressed: onEstimatePreview,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: _Action(
              icon: Icons.receipt_long_outlined,
              label: 'In hóa đơn',
              hint: 'Xem hóa đơn đã thanh toán được Backend xác minh',
              onPressed: onInvoice,
            ),
          ),
          if (!paid) const SizedBox(width: 7),
          if (!paid)
            Expanded(
              child: _Action(
                icon: Icons.payments_outlined,
                label: 'Thanh toán',
                hint: 'Thanh toán hóa đơn tổng hợp của phiên bàn',
                primary: true,
                onPressed: onPay,
              ),
            ),
        ],
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.hint,
    this.onPressed,
    this.primary = false,
  });
  final IconData icon;
  final String label, hint;
  final VoidCallback? onPressed;
  final bool primary;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: hint,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          backgroundColor: primary
              ? AppColors.primaryContainer
              : AppColors.surface,
          foregroundColor: primary ? AppColors.onPrimary : AppColors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    ),
  );
}
