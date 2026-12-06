import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/recovery_journal.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'money_dialogs.dart';
import 'receipt_preview_dialog.dart';
import 'work_orders_table.dart' show orderWhen;

/// One takeaway order with what the Backend says about its payment, the cash / transfer buttons and the hand-over. The order is the one
/// the takeaway controller has selected; [onBack] (a narrow window) goes back to the list.
class TakeawayDetail extends StatelessWidget {
  const TakeawayDetail({required this.controller, this.onBack, super.key});
  final DesktopCashierController controller;
  final VoidCallback? onBack;

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
    String action,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              key: const Key('takeaway-confirm-action'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final t = c.takeaway;
    final pay = c.payments;
    final order = t.detail;
    if (t.selectedId == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một đơn mang về',
        message: 'Món, thanh toán và việc giao món hiện ở đây.',
      );
    }
    if (order == null) {
      return t.detailMessage != null
          ? DesktopMessageView(
              icon: Icons.cloud_off_outlined,
              title: 'Chưa mở được đơn',
              message: t.detailMessage,
              actionLabel: 'Thử lại',
              onAction: t.reloadDetail,
            )
          : const DesktopMessageView(
              icon: Icons.hourglass_empty,
              title: 'Đang tải đơn…',
              busy: true,
            );
    }
    final entry = pay.takeawayEntry(order.id);
    final mine = pay.takeawayOrderId == order.id;
    final settlement = t.settlement;
    final payBusy = pay.takeawayBusy || pay.anyBusy;
    final canPay =
        pay.enabled && order.canCollectCash && entry == null && !payBusy;
    // The bill can be printed at any time: an estimate while unpaid, the invoice once paid.
    final canPrint = !order.isVoid;
    final footerHasButtons = canPay || order.canDeliver || canPrint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Scrollbar(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (onBack != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('takeaway-detail-back'),
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Danh sách mang về'),
                    ),
                  ),
                Text(
                  'Đơn ${order.code}',
                  key: const Key('takeaway-title'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${t.nameOf(order) ?? 'Khách không để tên'} · ${mainTime(order.createdAt)}',
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    DesktopChip(order.statusLabel),
                    DesktopChip(order.paymentLabel),
                    if (order.pickupSlotStart != null)
                      DesktopChip(
                        'Hẹn lấy ${orderWhen(order.pickupSlotStart!)}',
                        key: const Key('takeaway-pickup-slot'),
                      ),
                    if (order.deliveredAt != null)
                      DesktopChip('Giao lúc ${mainTime(order.deliveredAt!)}'),
                  ],
                ),
                const SizedBox(height: 10),
                if (entry != null)
                  _PendingPayment(
                    controller: c,
                    entry: entry,
                    order: order,
                    confirm: (title, body, action) =>
                        _confirm(context, title, body, action),
                  ),
                if (mine && pay.takeawayProblem != null)
                  DesktopBanner(
                    message: pay.takeawayProblem!,
                    isError: true,
                    onClose: pay.dismissTakeaway,
                  ),
                if (mine && pay.takeawayNotice != null)
                  DesktopBanner(
                    message: pay.takeawayNotice!,
                    onClose: pay.dismissTakeaway,
                  ),
                if (t.deliverProblem != null)
                  DesktopBanner(
                    message: t.deliverProblem!,
                    isError: true,
                    onClose: t.dismissDeliver,
                  ),
                if (t.deliverNotice != null)
                  DesktopBanner(
                    message: t.deliverNotice!,
                    onClose: t.dismissDeliver,
                  ),
                const Divider(height: 24),
                if (t.detailLoading) const LinearProgressIndicator(),
                for (final item in order.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '${item['quantity'] ?? '?'} × ${item['productName'] ?? 'Món'}',
                    ),
                  ),
                const Divider(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Phải thu',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      formatVnd(order.amount),
                      key: const Key('takeaway-amount'),
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                if (settlement != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${settlement.label}${settlement.netReceived > 0 ? ' · đã ghi nhận ${formatVnd(settlement.netReceived)}' : ''}',
                      key: const Key('takeaway-settlement'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                if (!pay.enabled && order.canCollectCash)
                  const Text(
                    'Thu tiền đang tắt trên bản này. Xem đơn và giao món vẫn dùng được.',
                    key: Key('takeaway-payments-off'),
                    style: TextStyle(fontSize: 12, color: AppColors.outline),
                  ),
                if (!t.detailLoading)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const Key('takeaway-reload'),
                      onPressed: t.reloadDetail,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Tải lại đơn'),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Thu QR payOS cho đơn mang về, hủy đơn và hoàn tiền chưa có trên Windows.',
                  style: TextStyle(fontSize: 12, color: AppColors.outline),
                ),
              ],
            ),
          ),
        ),
        if (footerHasButtons)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerLow,
              border: Border(top: BorderSide(color: AppColors.outlineVariant)),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .3,
              ),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (canPrint)
                      OutlinedButton.icon(
                        key: const Key('takeaway-print'),
                        onPressed: () => showReceiptPreview(
                          context,
                          load: () => controller.history.loadReceipt(order),
                          printer: controller.receiptPrinter,
                          files: controller.receiptFiles,
                        ),
                        icon: const Icon(Icons.print_outlined),
                        label: const Text('In bill'),
                      ),
                    if (canPay)
                      FilledButton.icon(
                        key: const Key('takeaway-cash'),
                        onPressed: () async {
                          final tendered = await showCashCollectDialog(
                            context,
                            total: order.amount,
                          );
                          if (tendered != null) {
                            await pay.collectTakeaway(
                              order: order,
                              transfer: false,
                              tendered: tendered,
                            );
                          }
                        },
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Thu tiền mặt'),
                      ),
                    if (canPay)
                      OutlinedButton.icon(
                        key: const Key('takeaway-transfer'),
                        onPressed: () async {
                          final received = await showTransferConfirmDialog(
                            context,
                            total: order.amount,
                          );
                          if (received != null) {
                            await pay.collectTakeaway(
                              order: order,
                              transfer: true,
                              tendered: received,
                            );
                          }
                        },
                        icon: const Icon(Icons.account_balance_outlined),
                        label: const Text('Xác nhận chuyển khoản'),
                      ),
                    if (order.canDeliver)
                      FilledButton.icon(
                        key: const Key('takeaway-deliver'),
                        onPressed: t.delivering
                            ? null
                            : () async {
                                final ok = await _confirm(
                                  context,
                                  'Giao món cho khách?',
                                  'Đơn ${order.code} (${t.nameOf(order) ?? 'khách không để tên'}). Backend ghi nhận đã giao món; không hoàn tác trong ứng dụng này.',
                                  'Đã giao món',
                                );
                                if (ok) await t.deliver(order);
                              },
                        icon: t.delivering
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.local_cafe_outlined),
                        label: const Text('Giao món'),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A cash / transfer request on this order that got no answer: what is known and the ways out.
class _PendingPayment extends StatelessWidget {
  const _PendingPayment({
    required this.controller,
    required this.entry,
    required this.order,
    required this.confirm,
  });
  final DesktopCashierController controller;
  final PendingCommand entry;
  final MainOrder order;
  final Future<bool> Function(String title, String body, String action) confirm;

  @override
  Widget build(BuildContext context) {
    final pay = controller.payments;
    final stale = pay.isStale(entry);
    return Container(
      key: const Key('takeaway-uncertain'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stale
                ? 'Đơn đã hủy hoặc không còn thu được: yêu cầu thanh toán cũ không còn dùng được.'
                : 'Chưa nhận được phản hồi của Backend cho yêu cầu: ${entry.label}. Chưa biết tiền đã được ghi nhận hay chưa; không tạo yêu cầu thu mới.',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.onErrorContainer,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton(
                key: const Key('takeaway-check'),
                onPressed: pay.takeawayBusy
                    ? null
                    : () => pay.checkTakeaway(order.id),
                child: const Text('Kiểm tra với Backend'),
              ),
              if (!stale)
                FilledButton(
                  key: const Key('takeaway-resend'),
                  onPressed: pay.takeawayBusy
                      ? null
                      : () => pay.retryTakeaway(order.id),
                  child: const Text('Gửi lại đúng yêu cầu cũ'),
                ),
              TextButton(
                key: const Key('takeaway-discard'),
                onPressed: pay.takeawayBusy
                    ? null
                    : () async {
                        if (await confirm(
                          'Bỏ yêu cầu chưa xác minh?',
                          'Chỉ bỏ khi bạn đã kiểm tra Backend và chắc chắn khoản thu này không xảy ra. Nếu nó thực ra đã có hiệu lực, thu lại sẽ ghi nhận hai lần.',
                          'Đã kiểm tra, bỏ',
                        )) {
                          await pay.discardEntry(entry);
                        }
                      },
                child: const Text('Bỏ (đã kiểm tra)'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
