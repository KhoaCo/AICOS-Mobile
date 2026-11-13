import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TableDetailActionBar extends StatelessWidget {
  const TableDetailActionBar({
    required this.billActionLabel,
    required this.onViewBill,
    required this.onAddItems,
    this.showBillAction = true,
    this.billActionEnabled = true,
    this.showAddItems = true,
    this.showPaymentAction = false,
    this.onPayment,
    super.key,
  });

  final String billActionLabel;
  final VoidCallback onViewBill;
  final VoidCallback onAddItems;
  final bool showBillAction;
  final bool billActionEnabled;
  final bool showAddItems;
  final bool showPaymentAction;
  final VoidCallback? onPayment;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: Color(0x18000000),
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            if (showAddItems) ...[
              Expanded(
                child: _SecondaryAction(
                  icon: Icons.add_circle_outline,
                  label: 'Gọi thêm món',
                  onPressed: onAddItems,
                ),
              ),
              const SizedBox(width: 7),
            ],
            if (showBillAction) ...[
              Expanded(
                child: _SecondaryAction(
                  icon: Icons.receipt_long_outlined,
                  label: billActionLabel,
                  onPressed: billActionEnabled ? onViewBill : null,
                ),
              ),
            ],
            if (showPaymentAction) ...[
              const SizedBox(width: 7),
              Expanded(
                child: _SecondaryAction(
                  icon: Icons.payments_outlined,
                  label: 'Thanh toán',
                  onPressed: onPayment,
                  primary: true,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SecondaryAction extends StatelessWidget {
  const _SecondaryAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 68),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: primary
              ? AppColors.primaryContainer
              : AppColors.surface,
          foregroundColor: primary ? AppColors.onPrimary : AppColors.primary,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          side: const BorderSide(color: AppColors.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
