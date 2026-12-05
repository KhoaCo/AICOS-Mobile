import 'package:flutter/material.dart';

import '../../models/session_backend_bill.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// The money of the session's Bill as the overview of a table shows it: what was ordered (and how many items), the discount, and the
/// Bill of the whole session in large type. Tax and service fee appear only when the Backend charged them; [due] adds what is still to
/// collect. The figures are the Backend's; nothing is worked out here.
class BillOverviewTotals extends StatelessWidget {
  const BillOverviewTotals({
    required this.bill,
    this.due,
    this.onDiscount,
    super.key,
  });
  final SessionBackendBill bill;
  final int? due;

  /// Opens the discount of the session; when given, the discount row has a button for it ("Áp dụng", or "Sửa" once there is one).
  final VoidCallback? onDiscount;

  @override
  Widget build(BuildContext context) {
    final items = bill.lines.fold<int>(0, (sum, line) => sum + line.quantity);
    Widget row(
      String label,
      int value, {
      Key? key,
      IconData? icon,
      bool dim = false,
      Widget? action,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(label),
                if (icon != null)
                  Icon(icon, size: 14, color: AppColors.onSurfaceVariant),
              ],
            ),
          ),
          ?action,
          Text(
            formatVnd(value),
            key: key,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: dim ? AppColors.onSurfaceVariant : null,
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row('Tổng tiền món ($items món)', bill.subtotal),
        row(
          'Giảm giá',
          bill.discount,
          icon: Icons.sell_outlined,
          dim: bill.discount == 0,
          action: onDiscount == null
              ? null
              : TextButton(
                  key: const Key('bill-discount-edit'),
                  onPressed: onDiscount,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text(bill.discount == 0 ? 'Áp dụng' : 'Sửa'),
                ),
        ),
        if (bill.tax > 0) row('Thuế', bill.tax),
        if (bill.serviceFee > 0) row('Phí dịch vụ', bill.serviceFee),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: Divider(height: 1),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Text(
                'Tổng Bill phiên bàn',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              formatVnd(bill.total),
              key: const Key('bill-total'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        if (due != null) row('Còn phải thu', due!, key: const Key('bill-due')),
      ],
    );
  }
}
