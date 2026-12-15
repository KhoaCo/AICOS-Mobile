import 'dart:async';

import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/main_operations.dart';
import '../../models/session_backend_bill.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'money_dialogs.dart';
import '../billing/payment_checkout_qr.dart';

/// Why cash can or cannot be collected on this bill, from what the Backend returned: the result of the last command, an unanswered
/// earlier request, the paid receipt, or the reason collecting is blocked (pending QR, reconciliation, discount awaiting review,
/// cancellation under verification). It scrolls with the bill; the action itself is [BillCollectButton], pinned below.
class BillPaymentStatus extends StatelessWidget {
  const BillPaymentStatus({
    required this.controller,
    required this.session,
    required this.bill,
    super.key,
  });

  final DesktopCashierController controller;
  final MainTableSession session;
  final SessionBackendBill? bill;

  @override
  Widget build(BuildContext context) {
    final payments = controller.payments;
    final mine = payments.billSessionId == session.id;
    final uncertain = payments.uncertainFor(session.id);
    final b = bill;
    final payment = b?.payment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 24),
        if (mine && payments.billProblem != null)
          DesktopBanner(
            message: payments.billProblem!,
            isError: true,
            onClose: payments.dismissBill,
          ),
        if (mine && payments.billNotice != null)
          DesktopBanner(
            message: payments.billNotice!,
            onClose: payments.dismissBill,
          ),
        if (!payments.enabled)
          const Text(
            'Thu tiền trên Windows chưa được bật cho bản này. Dùng app điện thoại để thu tiền.',
            key: Key('payments-disabled'),
            style: TextStyle(fontSize: 12, color: AppColors.outline),
          )
        else if (uncertain)
          _Uncertain(controller: controller, sessionId: session.id)
        else if (b == null)
          const SizedBox.shrink()
        else if (b.paid)
          BillPaidSummary(bill: b)
        else if (b.needsReconciliation)
          const _Blocked('Bill cần đối soát. Chưa thu tiền; liên hệ quản lý.')
        else if (b.pending)
          _QrPending(controller: controller, session: session, bill: b)
        else if (b.discountReviewRequired)
          const _Blocked('Giảm giá đang chờ duyệt. Chưa thu tiền.')
        else if (b.quote['orderCancellationPending'] == true)
          const _Blocked('Đang xác minh hủy đơn. Chưa thu tiền.')
        else if (b.payment?.neverLinked == true && !b.canCollect)
          const _Blocked(
            'Lần tạo QR payOS trước bị lỗi (payOS không phản hồi) và hệ thống vẫn giữ bill này, nên chưa thu được bằng cách nào. Nhờ quản lý hoặc kỹ thuật gỡ lần thử lỗi.',
          )
        else if (!b.canCollect)
          const _Blocked('Bill này chưa thể thu tiền.'),
        if (payments.enabled &&
            b != null &&
            payment != null &&
            !b.paid &&
            !uncertain)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Giao dịch gần nhất: ${payment.method} · ${payment.status}',
              style: const TextStyle(fontSize: 12, color: AppColors.outline),
            ),
          ),
      ],
    );
  }
}

/// The "Thanh toán" menu (cash, payOS QR, bank transfer). It only exists for a bill the Backend says can be collected, with the payment feature on and no earlier
/// request waiting for an answer. Collecting runs: fresh shift check, amount dialog with an explicit "received" tick, a fresh bill read that
/// must still match the one confirmed, then the command.
class BillCollectButton extends StatelessWidget {
  const BillCollectButton({
    required this.controller,
    required this.session,
    required this.bill,
    super.key,
  });

  final DesktopCashierController controller;
  final MainTableSession session;
  final SessionBackendBill? bill;

  /// Whether the button is on screen: the feature is on, the bill is read and can be collected, and no payment of this session is unsettled.
  static bool isShown(
    DesktopCashierController controller,
    MainTableSession session,
    SessionBackendBill? bill,
  ) =>
      controller.payments.enabled &&
      bill != null &&
      !controller.payments.uncertainFor(session.id) &&
      bill.canCollect;

  Future<void> _collect(BuildContext context, SessionBackendBill bill) async {
    final payments = controller.payments;
    final check = await payments.precheck();
    if (check == null || !context.mounted) return;
    if (!check.allowed) {
      final goToShift = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Chưa thể thu tiền mặt'),
          content: Text(
            check.needsOpenShift
                ? 'Bạn cần mở ca thu ngân tại chi nhánh này trước khi nhận tiền mặt.'
                : 'Hệ thống chưa sẵn sàng kiểm tra ca thu ngân. Thử lại sau.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Quay lại'),
            ),
            if (check.needsOpenShift)
              FilledButton(
                key: const Key('precheck-open-shift'),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Đến mở ca'),
              ),
          ],
        ),
      );
      if (goToShift == true) controller.showSection(CashierSection.home);
      return;
    }
    if (!context.mounted) return;
    final tendered = await showCashCollectDialog(context, total: bill.total);
    if (tendered == null) return;
    await payments.collectCash(
      session: session,
      shown: bill,
      tendered: tendered,
    );
  }

  Future<void> _transfer(BuildContext context, SessionBackendBill bill) async {
    final payments = controller.payments;
    final fixed = await payments.transferQr(bill, session.tableCode);
    if (!context.mounted) return;
    final received = await showTransferConfirmDialog(
      context,
      total: bill.total,
      qr: fixed?.payload,
      content: fixed?.content,
    );
    if (received == null) return;
    await payments.confirmTransfer(
      session: session,
      shown: bill,
      received: received,
    );
  }

  Future<void> _qr(BuildContext context, SessionBackendBill bill) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tạo QR payOS?'),
        content: Text(
          'Tạo QR cho ${formatVnd(bill.total)}. Khi QR đang chờ, không thu tiền mặt hay chuyển khoản cho bill này được cho đến khi khách thanh toán hoặc bạn hủy QR.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('create-qr-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tạo QR'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await controller.payments.createQr(session: session, shown: bill);
  }

  @override
  Widget build(BuildContext context) {
    final payments = controller.payments;
    final b = bill;
    if (b == null || !isShown(controller, session, b)) {
      return const SizedBox.shrink();
    }
    final busy = payments.billBusy;
    // One button, three ways to collect. The cash, QR and transfer flows below are unchanged: the same shift check, the same confirmations
    // and the same recovery journal entries; only the way to reach them is a menu.
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          key: const Key('cashier-collect-cash'),
          leadingIcon: const Icon(Icons.payments_outlined),
          onPressed: busy ? null : () => _collect(context, b),
          child: Text('Tiền mặt · ${formatVnd(b.total)}'),
        ),
        if (b.qrAvailable)
          MenuItemButton(
            key: const Key('cashier-create-qr'),
            leadingIcon: const Icon(Icons.qr_code_2),
            onPressed: busy ? null : () => _qr(context, b),
            child: const Text('QR payOS'),
          ),
        MenuItemButton(
          key: const Key('cashier-collect-transfer'),
          leadingIcon: const Icon(Icons.account_balance_outlined),
          onPressed: busy ? null : () => _transfer(context, b),
          child: const Text('Chuyển khoản'),
        ),
      ],
      builder: (context, menu, _) => FilledButton.icon(
        key: const Key('cashier-pay-menu'),
        onPressed: busy ? null : () => menu.isOpen ? menu.close() : menu.open(),
        icon: busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.payments_outlined),
        label: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text('Thanh toán')),
            Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }
}

class _Blocked extends StatelessWidget {
  const _Blocked(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    key: const Key('payment-blocked'),
    style: const TextStyle(color: AppColors.onSurfaceVariant),
  );
}

/// The paid bill's payment: how, when, and for cash what the customer handed over and the change.
class BillPaidSummary extends StatelessWidget {
  const BillPaidSummary({required this.bill, super.key});
  final SessionBackendBill bill;

  @override
  Widget build(BuildContext context) {
    final p = bill.payment;
    final method = p?.methodLabel ?? '';
    return Container(
      key: const Key('payment-paid'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.tertiaryFixed,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Đã thanh toán · $method',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.tertiary,
            ),
          ),
          if (p?.paidAt != null) Text('Lúc ${mainTime(p!.paidAt!)}'),
          if (p?.tendered != null) Text('Khách đưa ${formatVnd(p!.tendered)}'),
          if (p?.change != null && p!.change! > 0)
            Text('Tiền thối ${formatVnd(p.change)}'),
        ],
      ),
    );
  }
}

class _Uncertain extends StatelessWidget {
  const _Uncertain({required this.controller, required this.sessionId});
  final DesktopCashierController controller;
  final String sessionId;

  @override
  Widget build(BuildContext context) {
    final payments = controller.payments;
    final entry = payments.billEntry(sessionId);
    final stale = entry != null && payments.isStale(entry);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chưa rõ kết quả: ${entry?.label ?? 'yêu cầu thanh toán'}. Không làm thêm: có thể hệ thống đã ghi nhận. Gửi lại đúng yêu cầu cũ (không tạo giao dịch trùng) hoặc kiểm tra bill.',
            key: const Key('payment-uncertain'),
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
              if (!stale)
                FilledButton(
                  key: const Key('payment-retry'),
                  onPressed: payments.billBusy
                      ? null
                      : () => payments.retryBill(sessionId),
                  child: const Text('Gửi lại đúng yêu cầu cũ'),
                ),
              OutlinedButton(
                key: const Key('payment-check'),
                onPressed: payments.billBusy
                    ? null
                    : () => payments.checkBill(sessionId),
                child: const Text('Kiểm tra bill'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A QR attempt waiting for the customer. The QR is drawn only when the Backend returned a bank (VietQR) payload that is well-formed and
/// matches the amount; a payment page link is never drawn as a bank QR. The screen asks the Backend (which asks payOS) every few seconds
/// and the bill turns "paid" only when the Backend says so. Closing or leaving this screen does not cancel the QR.
class _QrPending extends StatefulWidget {
  const _QrPending({
    required this.controller,
    required this.session,
    required this.bill,
  });
  final DesktopCashierController controller;
  final MainTableSession session;
  final SessionBackendBill bill;

  @override
  State<_QrPending> createState() => _QrPendingState();
}

class _QrPendingState extends State<_QrPending> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      final foreground =
          state == null ||
          state == AppLifecycleState.resumed ||
          state == AppLifecycleState.inactive;
      if (mounted && foreground && !widget.bill.paid) {
        unawaited(widget.controller.payments.pollQr(widget.bill));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hủy QR payOS?'),
        content: const Text(
          'Khách sẽ không thanh toán bằng QR này được nữa. Hệ thống kiểm tra với payOS và chỉ hủy khi chưa có tiền về. Sau đó bạn thu bằng cách khác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Giữ QR'),
          ),
          FilledButton(
            key: const Key('cancel-qr-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hủy QR'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.controller.payments.cancelQr(widget.bill);
  }

  @override
  Widget build(BuildContext context) {
    final bill = widget.bill;
    final payment = bill.payment!;
    final payments = widget.controller.payments;
    final payos = payment.providerCode == 'PayOS';
    final bank = payment.verifiedBankQr;
    return Container(
      key: const Key('qr-pending'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            bill.qrIsTest
                ? 'QR thử nghiệm đang chờ (không phải tiền thật)'
                : 'Đang chờ khách thanh toán bằng QR',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.onSecondaryContainer,
            ),
          ),
          Text(
            formatVnd(bill.total),
            style: const TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (payment.expiresAt != null)
            Text(
              payment.qrExpired
                  ? 'QR đã hết hạn lúc ${mainTime(payment.expiresAt!)}.'
                  : 'QR hết hạn lúc ${mainTime(payment.expiresAt!)}.',
              key: const Key('qr-expiry'),
              style: const TextStyle(fontSize: 12),
            ),
          const SizedBox(height: 8),
          if (payment.qrExpired)
            const Text(
              'QR này không quét được nữa. Hủy QR để xóa nó, rồi thu tiền mặt, chuyển khoản hoặc tạo QR mới. Cho đến khi hủy, bill vẫn bị QR này giữ.',
              key: Key('qr-expired'),
            )
          else if (payos && bank != null) ...[
            Center(
              child: SizedBox(
                width: 220,
                child: PaymentCheckoutQr(
                  data: bank,
                  semanticsLabel:
                      'Quét bằng ứng dụng ngân hàng để chuyển khoản qua payOS',
                ),
              ),
            ),
            const Text(
              'Khách quét bằng ứng dụng ngân hàng. Kiểm tra đúng tài khoản nhận, số tiền và nội dung trước khi xác nhận.',
              key: Key('qr-bank-note'),
              style: TextStyle(fontSize: 12),
            ),
          ] else
            const Text(
              'Chưa có QR ngân hàng cho giao dịch này, nên không vẽ mã. Đối soát với payOS hoặc hủy QR.',
              key: Key('qr-no-bank'),
            ),
          const SizedBox(height: 8),
          const Text(
            'Chỉ khi hệ thống xác nhận mới tính là đã nhận tiền. Rời màn hình này không hủy QR.',
            style: TextStyle(fontSize: 12, color: AppColors.outline),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (payos)
                OutlinedButton(
                  key: const Key('qr-query'),
                  onPressed: payments.billBusy
                      ? null
                      : () => payments.queryQr(bill),
                  child: const Text('Đối soát với payOS'),
                ),
              if (payos && payments.enabled)
                OutlinedButton(
                  key: const Key('qr-cancel'),
                  onPressed: payments.billBusy ? null : _cancel,
                  child: const Text('Hủy QR'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
