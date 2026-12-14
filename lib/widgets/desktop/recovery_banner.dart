import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/recovery_journal.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Commands that were sent in an earlier run (or whose answer never came) and are still unsettled, read from the recovery journal.
/// Opening the app only lists them. Each can be checked against the Backend (a read), sent again verbatim (same key, same body — never a
/// new request), or dropped after the cashier has checked. Nothing here is sent by itself.
class RecoveryBanner extends StatelessWidget {
  const RecoveryBanner({required this.controller, super.key});
  final DesktopCashierController controller;

  Future<void> _discard(BuildContext context, PendingCommand entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bỏ yêu cầu chưa xác minh?'),
        content: Text(
          '${entry.label}\n\nChỉ bỏ khi bạn đã kiểm tra hệ thống (bill, ca hoặc đơn) và chắc chắn yêu cầu này không xảy ra. Nếu nó thực ra đã có hiệu lực, làm lại sẽ tạo bản thứ hai.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('recovery-discard-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Đã kiểm tra, bỏ'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.recoverDiscard(entry);
  }

  @override
  Widget build(BuildContext context) {
    final entries = controller.recoverable;
    final payments = controller.payments;
    final corrupt = controller.journal.corrupt;
    final other = controller.otherPending;
    final message = payments.recoveryProblem ?? payments.recoveryNotice;
    if (entries.isEmpty && !corrupt && other == 0 && message == null) {
      return const SizedBox.shrink();
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .4,
      ),
      child: SingleChildScrollView(
        child: Container(
          key: const Key('recovery-banner'),
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.errorContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (corrupt)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Sổ yêu cầu chưa xác minh trên máy này bị hỏng nên không biết yêu cầu nào còn dang dở. Kiểm tra bill, ca và đơn của chi nhánh bằng tay trước khi thu tiền hoặc gọi món lại.',
                    key: Key('recovery-corrupt'),
                    style: TextStyle(color: AppColors.onErrorContainer),
                  ),
                ),
              if (entries.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Có yêu cầu chưa xác minh từ lần chạy trước',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.onErrorContainer,
                    ),
                  ),
                ),
              if (entries.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Chưa biết hệ thống đã nhận hay chưa. Ứng dụng không tự gửi lại. Kiểm tra trước, rồi gửi lại đúng yêu cầu cũ hoặc bỏ.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.onErrorContainer,
                    ),
                  ),
                ),
              for (final (i, entry) in entries.indexed)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.label,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Gửi lúc ${mainTime(entry.createdAt.toLocal())}'
                        '${DateTime.now().difference(entry.createdAt) > const Duration(hours: 24) ? ' · đã hơn 24 giờ' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      if (payments.isStale(entry))
                        const Text(
                          'Bill đã đổi: yêu cầu cũ không còn dùng được.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.error,
                          ),
                        ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton(
                            key: Key('recovery-check-$i'),
                            onPressed: payments.recoveryBusy
                                ? null
                                : () => controller.recoverCheck(entry),
                            child: const Text('Kiểm tra lại với hệ thống'),
                          ),
                          if (entry.kind == PendingKind.order ||
                              entry.kind == PendingKind.takeawayCash ||
                              entry.kind == PendingKind.takeawayTransfer)
                            OutlinedButton(
                              key: Key('recovery-open-table-$i'),
                              onPressed: () =>
                                  controller.recoverOpenTable(entry),
                              child: Text(
                                entry.kind == PendingKind.order
                                    ? (entry.body['type'] == 'Takeaway'
                                          ? 'Mở danh sách mang về'
                                          : 'Mở bàn xem bill')
                                    : 'Mở đơn mang về',
                              ),
                            ),
                          if (!payments.isStale(entry))
                            FilledButton(
                              key: Key('recovery-resend-$i'),
                              onPressed: payments.recoveryBusy
                                  ? null
                                  : () => controller.recoverResend(entry),
                              child: const Text('Gửi lại đúng yêu cầu cũ'),
                            ),
                          TextButton(
                            key: Key('recovery-discard-$i'),
                            onPressed: payments.recoveryBusy
                                ? null
                                : () => _discard(context, entry),
                            child: const Text('Bỏ (đã kiểm tra)'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (other > 0)
                Text(
                  'Còn $other yêu cầu chưa xác minh của nhân viên hoặc chi nhánh khác trên máy này. Chúng được giữ nguyên, không hiện ở đây.',
                  key: const Key('recovery-other'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onErrorContainer,
                  ),
                ),
              if (message != null)
                DesktopBanner(
                  message: message,
                  isError: payments.recoveryProblem != null,
                  onClose: payments.dismissRecovery,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
