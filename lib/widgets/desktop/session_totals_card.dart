import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'session_discount_dialog.dart';

/// What the whole session comes to, from its bill: the subtotal, the discount (with the way to change it while the bill is open) and
/// the total after the discount. The cart that is not sent yet is not part of it.
class SessionTotalsCard extends StatelessWidget {
  const SessionTotalsCard({
    required this.cashier,
    required this.tableCode,
    required this.sessionId,
    super.key,
  });
  final DesktopCashierController cashier;
  final String tableCode, sessionId;

  @override
  Widget build(BuildContext context) {
    final bill = cashier.bill!;
    Widget row(String label, Widget value, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          value,
          ?trailing,
        ],
      ),
    );
    return Container(
      key: const Key('session-totals'),
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(
            'Tạm tính',
            Text(
              formatVnd(bill.subtotal),
              key: const Key('session-subtotal'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          row(
            'Giảm giá',
            Text(
              bill.discount == 0 ? '0đ' : '-${formatVnd(bill.discount)}',
              key: const Key('session-discount'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: bill.paid
                ? null
                : IconButton(
                    key: const Key('session-discount-edit'),
                    tooltip: 'Giảm giá phiên',
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      await showSessionDiscountDialog(
                        context,
                        repository: cashier.operations.sessionDiscount(
                          sessionId,
                          cashier.branchId,
                        ),
                        tableCode: tableCode,
                      );
                      await cashier.reloadBill();
                    },
                    icon: const Icon(Icons.percent, size: 18),
                  ),
          ),
          const Divider(height: 12),
          row(
            'Tổng sau giảm giá',
            Text(
              formatVnd(bill.total),
              key: const Key('session-total'),
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
