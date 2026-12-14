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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
                  hint: 'Xem hóa đơn đã thanh toán được hệ thống xác minh',
                  onPressed: onInvoice,
                ),
              ),
            ],
          ),
          if (!paid && onInvoice == null)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'In hóa đơn chỉ mở sau khi hệ thống xác nhận đã thanh toán. Dùng "In bill tạm tính" để in trước.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          if (!paid) const SizedBox(height: 8),
          if (!paid)
            _Action(
              icon: Icons.payments_outlined,
              label: 'Thanh toán',
              hint: 'Thanh toán hóa đơn tổng hợp của phiên bàn',
              primary: true,
              onPressed: onPay,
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
      constraints: BoxConstraints(minHeight: primary ? 56 : 48),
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
        child: primary
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 24),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}
