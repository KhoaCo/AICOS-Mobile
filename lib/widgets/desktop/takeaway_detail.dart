import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_takeaway_controller.dart'
    show emailFromNote, phoneFromNote;
import '../../desktop/recovery_journal.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'money_dialogs.dart';
import 'receipt_preview_dialog.dart';
import 'sent_order_card.dart' show OrderProgressSteps;
import 'session_discount_dialog.dart';
import 'takeaway_qr_panel.dart';
import 'work_orders_table.dart' show orderWhen;

/// One takeaway or counter order with what the Backend says about its payment, the "Thanh toán" menu (cash, payOS QR, transfer) and the
/// hand-over. The order is the one the takeaway controller has selected; [onBack] (a narrow window) goes back to the list.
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
    final qr = t.qr;
    final payBusy = pay.takeawayBusy || pay.anyBusy || qr.busy(order.id);
    // While a payOS QR waits (or its result is not known) the order is not collected any other way: the customer could pay both.
    final canPay =
        pay.enabled &&
        order.canCollectCash &&
        entry == null &&
        !payBusy &&
        !qr.blocks(order.id);
    Future<void> collectCash() async {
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
    }

    Future<void> confirmTransfer() async {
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
    }

    Future<void> createQr() async {
      final ok = await _confirm(
        context,
        'Tạo QR payOS?',
        'Tạo QR cho ${formatVnd(order.amount)}. Khi QR đang chờ, không thu tiền mặt hay chuyển khoản cho đơn này được cho đến khi khách thanh toán hoặc bạn hủy QR.',
        'Tạo QR',
      );
      if (ok) await qr.create(order);
    }

    // The discount is the Backend's: it refuses once a payment depends on the amount, and the totals shown are read back from it.
    final discount = order.discountAmount ?? 0;
    final showDiscount = discount > 0 || canPay;
    Future<void> openDiscount() async {
      await showSessionDiscountDialog(
        context,
        repository: c.operations.orderDiscount(order.id, c.branchId),
        orderCode: order.code,
      );
      await t.load(quiet: true);
    }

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
                    // A linked account is "khách quen"; a phone with no account is "khách lạ"; an order with neither says nothing.
                    if (order.customerId != null)
                      const DesktopChip(
                        'Khách quen',
                        key: Key('takeaway-customer-member'),
                        color: AppColors.tertiaryFixed,
                        onColor: AppColors.tertiary,
                      )
                    else if (phoneFromNote(order.note) != null ||
                        emailFromNote(order.note) != null)
                      const DesktopChip(
                        'Khách lạ',
                        key: Key('takeaway-customer-stranger'),
                      ),
                    if (phoneFromNote(order.note) case final phone?)
                      DesktopChip(
                        'SĐT $phone',
                        key: const Key('takeaway-customer-phone'),
                      ),
                    if (emailFromNote(order.note) case final email?)
                      DesktopChip(
                        email,
                        key: const Key('takeaway-customer-email'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (!order.isVoid)
                  Padding(
                    key: const Key('takeaway-progress'),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: OrderProgressSteps(order: order),
                  ),
                if (entry != null)
                  _PendingPayment(
                    controller: c,
                    entry: entry,
                    order: order,
                    confirm: (title, body, action) =>
                        _confirm(context, title, body, action),
                  ),
                if (qr.showsPanel(order.id))
                  TakeawayQrPanel(qr: qr, order: order),
                if (qr.notice != null)
                  DesktopBanner(
                    key: const Key('takeaway-qr-notice'),
                    message: qr.notice!,
                    onClose: qr.dismiss,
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
                if (showDiscount) ...[
                  Row(
                    children: [
                      const Expanded(child: Text('Tạm tính')),
                      Text(
                        formatVnd(
                          order.originalAmount ?? order.amount + discount,
                        ),
                        key: const Key('takeaway-subtotal'),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Expanded(child: Text('Giảm giá')),
                      Text(
                        discount == 0 ? '0đ' : '-${formatVnd(discount)}',
                        key: const Key('takeaway-discount'),
                      ),
                      if (canPay)
                        IconButton(
                          key: const Key('takeaway-discount-edit'),
                          tooltip: 'Giảm giá đơn',
                          visualDensity: VisualDensity.compact,
                          onPressed: openDiscount,
                          icon: const Icon(Icons.percent, size: 18),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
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
                if (pay.enabled &&
                    order.canCollectCash &&
                    qr.releasedForGood(order.id))
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'QR payOS của đơn này đã hủy và hệ thống chưa cho tạo QR mới (bản cũ chỉ cho một QR mỗi đơn, hoặc kênh payOS đang tắt). Thu tiền mặt hoặc chuyển khoản; nếu khách muốn quét QR, tạo đơn mới.',
                      key: Key('takeaway-qr-released'),
                      style: TextStyle(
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
                  'Hủy đơn và hoàn tiền chưa có trên Windows.',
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
                    // The same discount as the % beside the total, as a labelled button like the table's "Áp dụng giảm giá".
                    if (canPay)
                      OutlinedButton.icon(
                        key: const Key('takeaway-discount-apply'),
                        onPressed: openDiscount,
                        icon: const Icon(Icons.percent),
                        label: const Text('Áp dụng giảm giá'),
                      ),
                    // One button, three ways to collect, like the table's bill. The cash and transfer flows are unchanged (same shift
                    // check, same recovery journal); the QR is the Backend's staff payOS QR of this order.
                    if (canPay)
                      MenuAnchor(
                        menuChildren: [
                          MenuItemButton(
                            key: const Key('takeaway-cash'),
                            leadingIcon: const Icon(Icons.payments_outlined),
                            onPressed: collectCash,
                            child: Text(
                              'Tiền mặt · ${formatVnd(order.amount)}',
                            ),
                          ),
                          if (qr.canCreate(order.id))
                            MenuItemButton(
                              key: const Key('takeaway-qr'),
                              leadingIcon: const Icon(Icons.qr_code_2),
                              onPressed: createQr,
                              child: const Text('QR payOS'),
                            ),
                          MenuItemButton(
                            key: const Key('takeaway-transfer'),
                            leadingIcon: const Icon(
                              Icons.account_balance_outlined,
                            ),
                            onPressed: confirmTransfer,
                            child: const Text('Chuyển khoản'),
                          ),
                        ],
                        builder: (context, menu, _) => FilledButton.icon(
                          key: const Key('takeaway-pay-menu'),
                          onPressed: () =>
                              menu.isOpen ? menu.close() : menu.open(),
                          icon: const Icon(Icons.payments_outlined),
                          label: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(child: Text('Thanh toán')),
                              Icon(Icons.arrow_drop_down),
                            ],
                          ),
                        ),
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
                                  'Đơn ${order.code} (${t.nameOf(order) ?? 'khách không để tên'}). Hệ thống ghi nhận đã giao món; không hoàn tác trong ứng dụng này.',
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
                : 'Chưa nhận được phản hồi của hệ thống cho yêu cầu: ${entry.label}. Chưa biết tiền đã được ghi nhận hay chưa; không tạo yêu cầu thu mới.',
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
                child: const Text('Kiểm tra lại với hệ thống'),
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
                          'Chỉ bỏ khi bạn đã kiểm tra hệ thống và chắc chắn khoản thu này không xảy ra. Nếu nó thực ra đã có hiệu lực, thu lại sẽ ghi nhận hai lần.',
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
