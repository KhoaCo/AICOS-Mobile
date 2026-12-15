import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../desktop/transaction_owners.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'transactions_table.dart';

/// The open transaction: what the Backend recorded, with the reference whole and a way to copy it. [owner] (its shift and cashier) is
/// found by the controller; null while it is being read. [onBack] (a narrow window) goes back to the list; [onOpenOrders]
/// opens the Hóa đơn page.
class TransactionDetailPanel extends StatelessWidget {
  const TransactionDetailPanel({
    required this.row,
    this.owner,
    this.onBack,
    this.onOpenOrders,
    super.key,
  });
  final JsonObject? row;
  final TransactionOwner? owner;
  final VoidCallback? onBack, onOpenOrders;

  /// The shift line: a collection with no shift (a QR or bank transfer, or cash taken while no shift was open) says so.
  String _shift(JsonObject r) => r['shiftId'] == null
      ? 'Không thuộc ca nào'
      : owner == null
      ? 'Đang đọc…'
      : owner!.shift ?? 'Chưa đọc được';

  /// The cashier line: money that came through the payment gateway or the bank has no cashier.
  String _cashier(JsonObject r) =>
      r['cashierId'] == null && r['shiftId'] == null
      ? 'Không có (khách trả qua cổng thanh toán)'
      : owner == null
      ? 'Đang đọc…'
      : owner!.cashier ?? 'Chưa đọc được';

  @override
  Widget build(BuildContext context) {
    final r = row;
    if (r == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một giao dịch',
        message: 'Số tiền, phương thức, thời gian và mã tham chiếu hiện ở đây.',
      );
    }
    final reference = r['reference']?.toString() ?? '';
    final isQr = ReportMethod.of(r) == ReportMethod.qr;
    final forBill = r['billId'] != null || r['orderId'] != null;
    Widget line(IconData icon, String label, String value, {Key? key}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 10),
              SizedBox(
                width: 96,
                child: Text(
                  label,
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
              ),
              Expanded(
                child: SelectableText(
                  value,
                  key: key,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        key: const Key('tx-detail'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The buttons stay under the scrolling part so they are never pushed out of a short panel.
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onBack != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('tx-back'),
                        onPressed: onBack,
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Danh sách giao dịch'),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          'Chi tiết giao dịch\n#${shortTxnRef(reference)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      transactionStatusChip(
                        r,
                        key: const Key('tx-detail-status'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  line(
                    Icons.receipt_long_outlined,
                    'Thu cho',
                    transactionKind(r),
                    key: const Key('tx-kind'),
                  ),
                  line(
                    Icons.work_history_outlined,
                    'Ca thu ngân',
                    _shift(r),
                    key: const Key('tx-shift'),
                  ),
                  line(
                    Icons.person_outline,
                    'Thu ngân',
                    _cashier(r),
                    key: const Key('tx-cashier'),
                  ),
                  line(
                    Icons.schedule,
                    'Thời gian',
                    mainTime(
                      DateTime.parse(r['paidAtUtc'] as String).toLocal(),
                    ),
                  ),
                  line(
                    Icons.payments_outlined,
                    'Phương thức',
                    ReportMethod.labelOf(r),
                  ),
                  line(
                    Icons.tag,
                    'Mã tham chiếu',
                    reference,
                    key: const Key('tx-detail-ref'),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed.withValues(alpha: .5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    // A wrap: when the amount is big (or the text large) it goes under the label instead of overflowing.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'Số tiền thanh toán',
                          style: TextStyle(fontSize: 15),
                        ),
                        Text(
                          formatVnd(wholeVnd(r['amount'])),
                          key: const Key('tx-detail-amount'),
                          style: const TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (r['recovered'] == true)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Phục hồi đối soát',
                        key: Key('tx-recovered'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (isQr)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Giao dịch QR chỉ chuyển thành công khi hệ thống thanh toán xác nhận.',
                              key: Key('tx-qr-note'),
                              style: TextStyle(
                                fontSize: 13,
                                fontStyle: FontStyle.italic,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (forBill && onOpenOrders != null)
                FilledButton(
                  key: const Key('tx-open-orders'),
                  onPressed: onOpenOrders,
                  child: const Text('Xem hóa đơn'),
                ),
              OutlinedButton.icon(
                key: const Key('tx-copy'),
                onPressed: reference.isEmpty
                    ? null
                    : () async {
                        await Clipboard.setData(ClipboardData(text: reference));
                        if (context.mounted) {
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            const SnackBar(
                              content: Text('Đã sao chép mã tham chiếu.'),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.copy_outlined, size: 18),
                label: const Text('Sao chép mã'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
