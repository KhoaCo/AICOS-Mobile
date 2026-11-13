import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The estimate opens a preview. There is no printer or bill payment contract yet.
class SessionBillActionBar extends StatelessWidget {
  const SessionBillActionBar({required this.onEstimatePreview, super.key});
  final VoidCallback? onEstimatePreview;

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
          const Expanded(
            child: _Action(
              icon: Icons.receipt_long_outlined,
              label: 'In hóa đơn',
              hint: 'Cần hóa đơn đã thanh toán được xác minh và kết nối máy in',
            ),
          ),
          const SizedBox(width: 7),
          const Expanded(
            child: _Action(
              icon: Icons.payments_outlined,
              label: 'Thanh toán',
              hint: 'Chưa có API thanh toán theo phiên bàn',
              primary: true,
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
