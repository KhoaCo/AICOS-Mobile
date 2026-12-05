import 'package:flutter/material.dart';

import '../../desktop/desktop_shifts_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'shifts_table.dart';

String _when(Object? iso) {
  final parsed = DateTime.tryParse(iso?.toString() ?? '');
  return parsed == null ? 'chưa rõ giờ' : mainTime(parsed.toLocal());
}

/// The chosen shift: who and when, the cash (opening, collected, expected, counted, the difference) and its confirmed transactions, all as
/// the Backend reports them. [onBack] (a narrow window) goes back to the list.
class ShiftDetailPanel extends StatelessWidget {
  const ShiftDetailPanel({required this.shifts, this.onBack, super.key});
  final DesktopShiftsController shifts;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final s = shifts;
    final row = s.detail;
    if (s.selectedId == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một ca',
        message: 'Tiền đầu ca, tiền thu, chênh lệch và giao dịch hiện ở đây.',
      );
    }
    if (row == null) {
      return s.detailMessage != null
          ? DesktopMessageView(
              icon: Icons.cloud_off_outlined,
              title: 'Chưa mở được ca',
              message: s.detailMessage,
              actionLabel: 'Thử lại',
              onAction: s.reloadDetail,
            )
          : const DesktopMessageView(
              icon: Icons.hourglass_empty,
              title: 'Đang tải ca…',
              busy: true,
            );
    }
    final (label, background, foreground) = shiftChip(row);
    final difference = shiftMoney(row['difference']);
    final transactions = row['transactions'];
    final bills = row['paidBills'];
    Widget line(
      Key key,
      String text,
      int? value, {
      bool bold = false,
      Color? color,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : null,
                color: color,
              ),
            ),
          ),
          Text(
            value == null ? 'Chưa có' : formatVnd(value),
            key: key,
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
    return Scrollbar(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('shifts-detail-back'),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Danh sách ca'),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Ca ${row['code']}',
                  key: const Key('shifts-title'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              DesktopChip(label, color: background, onColor: foreground),
            ],
          ),
          Text(
            '${row['cashierName'] ?? 'Chưa xác minh tên'} · ${row['status'] == 'OPEN' ? 'đang mở' : 'đã kết ca'}',
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
          Text(
            'Mở ${_when(row['openedAtUtc'])}${row['closedAtUtc'] == null ? '' : ' · kết ${_when(row['closedAtUtc'])}'}',
            style: const TextStyle(fontSize: 12, color: AppColors.outline),
          ),
          if (row['needsReconciliation'] == true)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Ca có khoản thanh toán cần đối soát nên chưa kết ca được.',
                key: Key('shifts-reconcile'),
                style: TextStyle(color: AppColors.error),
              ),
            ),
          const SizedBox(height: 12),
          if (s.detailLoading) const LinearProgressIndicator(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                line(
                  const Key('shifts-opening'),
                  'Tiền đầu ca',
                  shiftMoney(row['openingCash']),
                ),
                line(
                  const Key('shifts-cash'),
                  'Tiền mặt đã thu',
                  shiftMoney(row['cashCollected']),
                ),
                line(
                  const Key('shifts-expected'),
                  'Tiền mặt dự kiến',
                  shiftMoney(row['expectedCash']),
                ),
                line(
                  const Key('shifts-counted'),
                  'Tiền mặt kiểm đếm',
                  shiftMoney(row['countedCash']),
                ),
                if (difference != null) ...[
                  const Divider(height: 12),
                  line(
                    const Key('shifts-difference'),
                    difference == 0
                        ? 'Chênh lệch (khớp)'
                        : 'Chênh lệch ${difference > 0 ? '(thừa)' : '(thiếu)'}',
                    difference,
                    bold: true,
                    color: shiftDifferenceColor(row),
                  ),
                ],
              ],
            ),
          ),
          if (transactions is int)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                '$transactions giao dịch${bills is int ? ' · $bills hóa đơn bàn đã thu' : ''}',
                key: const Key('shifts-stats'),
                style: const TextStyle(color: AppColors.onSurfaceVariant),
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 14, bottom: 6),
            child: Text(
              'Giao dịch trong ca',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
          ),
          if (s.transactionsError != null)
            Text(
              s.transactionsError!,
              key: const Key('shifts-transactions-error'),
              style: const TextStyle(color: AppColors.error),
            ),
          if (s.transactionsError == null && s.transactions.isEmpty)
            const Text(
              'Chưa có giao dịch đã xác nhận trong ca này.',
              key: Key('shifts-no-transactions'),
              style: TextStyle(color: AppColors.onSurfaceVariant),
            ),
          for (final t in s.transactions)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.outlineVariant),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t['billId'] == null ? 'Đơn hàng' : 'Bill phiên bàn'} · ${t['reference'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${t['method'] == 'Cash' ? 'Tiền mặt' : 'Thanh toán trực tuyến'} · ${_when(t['paidAtUtc'])}'
                          '${t['recovered'] == true ? ' · phục hồi đối soát' : ''}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatVnd(shiftMoney(t['amount'])),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          if (s.transactions.length >= 100)
            const Text(
              'Hiển thị tối đa 100 giao dịch gần nhất.',
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            ),
          const SizedBox(height: 8),
          const Text(
            'QR chưa phân bổ vào ca; khoản thu không phải doanh thu thuần.',
            style: TextStyle(fontSize: 12, color: AppColors.outline),
          ),
          if (!s.detailLoading)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('shifts-reload'),
                onPressed: s.reloadDetail,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Tải lại ca'),
              ),
            ),
        ],
      ),
    );
  }
}
