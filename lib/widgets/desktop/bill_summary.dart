import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../models/session_backend_bill.dart';
import '../../theme/app_theme.dart';
import 'bill_overview_totals.dart';
import 'bill_payment_section.dart' show BillPaidSummary;
import 'desktop_state_views.dart';
import 'order_group_card.dart';

/// Flags the Backend put on a bill that stop or change collecting (not "paid / unpaid": the table state already says that).
class BillFlags extends StatelessWidget {
  const BillFlags({required this.bill, super.key});
  final SessionBackendBill bill;

  @override
  Widget build(BuildContext context) {
    final flags = <Widget>[
      if (bill.needsReconciliation)
        const DesktopChip(
          'Cần đối soát',
          color: AppColors.errorContainer,
          onColor: AppColors.onErrorContainer,
        )
      else if (bill.pending)
        const DesktopChip(
          'Đang chờ QR',
          color: AppColors.secondaryFixed,
          onColor: AppColors.onSecondaryContainer,
        ),
      if (bill.discountReviewRequired)
        const DesktopChip(
          'Giảm giá chờ duyệt',
          color: AppColors.errorContainer,
          onColor: AppColors.onErrorContainer,
        ),
      if (bill.quote['orderCancellationPending'] == true)
        const DesktopChip(
          'Đang xác minh hủy đơn',
          color: AppColors.errorContainer,
          onColor: AppColors.onErrorContainer,
        ),
    ];
    if (flags.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(spacing: 6, runSpacing: 4, children: flags),
    );
  }
}

/// The whole bill in a dialog (read only, with a button to print it when [onPrint] is given): every order with its lines and the state the Backend gives it, the totals down to
/// what is still to collect, and, once paid, how it was paid.
Future<void> showBillDetailDialog(
  BuildContext context, {
  required SessionBackendBill bill,
  required String tableCode,
  required List<MainOrder> orders,
  VoidCallback? onPrint,
}) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    key: const Key('bill-detail-dialog'),
    title: Text('Bill bàn $tableCode'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            BillFlags(bill: bill),
            for (final group in OrderGroupCard.group(bill.lines).entries)
              OrderGroupCard(
                code: group.key,
                lines: group.value,
                order: orders.where((o) => o.code == group.key).firstOrNull,
              ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: BillOverviewTotals(bill: bill, due: bill.amounts.due),
            ),
            if (bill.paid) ...[
              const SizedBox(height: 10),
              BillPaidSummary(bill: bill),
            ],
          ],
        ),
      ),
    ),
    actions: [
      if (onPrint != null)
        OutlinedButton.icon(
          key: const Key('bill-detail-print'),
          onPressed: onPrint,
          icon: const Icon(Icons.print_outlined, size: 18),
          label: const Text('In bill'),
        ),
      TextButton(
        key: const Key('bill-detail-close'),
        onPressed: () => Navigator.pop(dialogContext),
        child: const Text('Đóng'),
      ),
    ],
  ),
);
