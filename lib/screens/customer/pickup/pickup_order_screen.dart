import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../controllers/customer/customer_hub.dart';
import '../../../controllers/customer/pickup_controller.dart';
import '../../../models/customer/pickup_models.dart';
import '../../../repositories/customer/demo_pickup_repository.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/display_formatters.dart';
import '../../../widgets/customer/customer_state_views.dart';

/// One pickup order: the code to show at the counter, payment and preparation as two separate lines, the countdown while the slot is held,
/// the payment (test-only QR in Demo) and what to do next. The order is "paid" only when a read of the server says so.
class PickupOrderScreen extends StatefulWidget {
  const PickupOrderScreen({
    required this.hub,
    required this.orderId,
    this.justPlaced = false,
    super.key,
  });
  final CustomerHub hub;
  final String orderId;
  final bool justPlaced;

  @override
  State<PickupOrderScreen> createState() => _PickupOrderScreenState();
}

class _PickupOrderScreenState extends State<PickupOrderScreen> {
  late final PickupController _pickup = widget.hub.pickup!;
  Timer? _timer;
  var _refreshing = false;
  var _ticks = 0;

  /// While an online payment is pending the screen asks the server this often, so a paid order shows as paid without a tap.
  static const _pollSeconds = 6;

  /// The success message is for the moment the money arrives while this screen is open, once; a paid order opened later shows the banner only.
  var _sawAwaiting = false;
  var _celebrated = false;

  @override
  void initState() {
    super.initState();
    _pickup.addListener(_watchPaid);
    _watchPaid();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_pickup.checkPayment(widget.orderId));
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final order = _pickup.orderById(widget.orderId);
      final due = order?.paymentDueAt;
      // The hold ran out on this phone's clock: ask the server what became of the order instead of guessing.
      if (order != null &&
          order.stage == PickupStage.awaitingPayment &&
          due != null &&
          !_pickup.now.isBefore(due) &&
          !_refreshing) {
        _refreshing = true;
        _pickup
            .checkPayment(widget.orderId)
            .whenComplete(() => _refreshing = false);
      }
      _ticks++;
      final attempt = _pickup.attempts[widget.orderId];
      if (order != null &&
          order.stage == PickupStage.awaitingPayment &&
          attempt != null &&
          attempt.state == PickupAttemptState.pending &&
          _ticks % _pollSeconds == 0 &&
          !_refreshing) {
        _refreshing = true;
        _pickup
            .checkPayment(widget.orderId)
            .whenComplete(() => _refreshing = false);
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pickup.removeListener(_watchPaid);
    super.dispose();
  }

  void _watchPaid() {
    final order = _pickup.orderById(widget.orderId);
    if (order == null) return;
    if (order.stage == PickupStage.awaitingPayment) _sawAwaiting = true;
    if (_sawAwaiting && !_celebrated && order.payment == PickupPayment.paid) {
      _celebrated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_showPaid(order));
      });
    }
  }

  Future<void> _showPaid(PickupOrder order) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const ValueKey('pickup-paid-dialog'),
      icon: const Icon(Icons.check_circle, color: AppColors.tertiary, size: 64),
      title: const Text('Thanh toán thành công', textAlign: TextAlign.center),
      content: Text(
        'Đã nhận ${formatVnd(order.total)} cho đơn ${order.code}.\n'
        'Đến chi nhánh lúc ${hourMinute(order.slotStart)} và đưa mã đơn cho nhân viên để nhận món.',
        textAlign: TextAlign.center,
        style: const TextStyle(height: 1.4),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          key: const ValueKey('pickup-paid-done'),
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Xong'),
        ),
      ],
    ),
  );

  Future<void> _pay() async {
    final attempt = await _pickup.startPayment(widget.orderId);
    if (!mounted) return;
    if (attempt == null) {
      showCustomerMessage(
        context,
        _pickup.payError ?? 'Chưa tạo được mã thanh toán.',
        error: true,
      );
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hủy đơn đặt trước?'),
        content: const Text(
          'Đơn chưa thanh toán sẽ được hủy ngay và khung giờ được trả lại.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Giữ đơn'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hủy đơn'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = await _pickup.cancelOrder(widget.orderId);
    if (!mounted) return;
    showCustomerMessage(
      context,
      done ? 'Đã hủy đơn.' : (_pickup.payError ?? 'Chưa hủy được đơn.'),
      error: !done,
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _pickup,
    builder: (context, _) {
      final order = _pickup.orderById(widget.orderId);
      return Scaffold(
        appBar: AppBar(title: Text(order?.code ?? 'Đơn đặt trước')),
        body: SafeArea(
          child: order == null
              ? CustomerEmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: 'Không tìm thấy đơn',
                  message:
                      _pickup.ordersError ??
                      'Đơn này không còn trong danh sách.',
                  actionLabel: 'Thử lại',
                  onAction: () => _pickup.checkPayment(widget.orderId),
                )
              : CustomerContentBox(
                  maxWidth: 640,
                  child: RefreshIndicator(
                    onRefresh: () => _pickup.checkPayment(widget.orderId),
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _CodeCard(
                          order: order,
                          branch: _pickup.branchLabel(order),
                        ),
                        const SizedBox(height: 12),
                        if (order.payment == PickupPayment.paid) ...[
                          _PaidBanner(order: order),
                          const SizedBox(height: 8),
                        ],
                        PickupStatusRows(order: order),
                        const SizedBox(height: 8),
                        Text(
                          order.stage.guidance,
                          key: const ValueKey('pickup-guidance'),
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                        if (order.stage == PickupStage.awaitingPayment)
                          _PaymentCard(
                            pickup: _pickup,
                            order: order,
                            onPay: _pay,
                            onCancel: _cancel,
                          ),
                        if (order.stage == PickupStage.expired)
                          const _Notice(
                            'Hết hạn giữ chỗ. Nếu bạn đã chuyển tiền sau khi đơn hết hạn, chi nhánh sẽ đối soát và liên hệ bạn; '
                            'ứng dụng không tự coi đơn là đã thanh toán.',
                          ),
                        if (order.payment == PickupPayment.paid &&
                            order.stage.active &&
                            order.stage != PickupStage.ready)
                          const _Notice(
                            'Đơn đã thanh toán nên không hủy được trên ứng dụng. Cần hỗ trợ, hãy liên hệ chi nhánh.',
                          ),
                        const SizedBox(height: 14),
                        _Lines(order: order),
                        if (widget.hub.demoPickup != null)
                          _DemoDriver(
                            demo: widget.hub.demoPickup!,
                            order: order,
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      );
    },
  );
}

/// The green confirmation of a paid order: it stays on the order, so the customer can show it again at the counter.
class _PaidBanner extends StatelessWidget {
  const _PaidBanner({required this.order});
  final PickupOrder order;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('pickup-paid-banner'),
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.tertiaryFixed,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.check_circle, color: AppColors.tertiary, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thanh toán thành công',
                style: TextStyle(
                  color: AppColors.tertiary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Đã nhận ${formatVnd(order.total)}. Lấy món lúc ${hourMinute(order.slotStart)}.',
                style: const TextStyle(color: AppColors.tertiary, height: 1.3),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The two lines the customer reads: money and preparation, never mixed into one word.
class PickupStatusRows extends StatelessWidget {
  const PickupStatusRows({required this.order, super.key});
  final PickupOrder order;

  @override
  Widget build(BuildContext context) {
    final (payLabel, payColor) = switch (order.payment) {
      PickupPayment.paid => ('Đã thanh toán', AppColors.tertiary),
      PickupPayment.refunded => ('Đã hoàn tiền', AppColors.tertiary),
      PickupPayment.unpaid when order.stage == PickupStage.awaitingPayment => (
        'Chờ thanh toán',
        AppColors.secondary,
      ),
      PickupPayment.unpaid => ('Chưa thu tiền', AppColors.outline),
    };
    return Column(
      children: [
        _Row(
          icon: Icons.payments_outlined,
          title: 'Thanh toán',
          value: payLabel,
          color: payColor,
          keyName: 'pickup-pay-status',
        ),
        const SizedBox(height: 6),
        _Row(
          icon: Icons.local_cafe_outlined,
          title: 'Chế biến',
          value: order.stage == PickupStage.awaitingPayment
              ? 'Chưa bắt đầu'
              : order.stage.label,
          color: order.stage.active ? AppColors.primary : AppColors.outline,
          keyName: 'pickup-prep-status',
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
    required this.keyName,
  });
  final IconData icon;
  final String title, value, keyName;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.surfaceContainerHighest),
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Text(title, style: const TextStyle(color: AppColors.onSurfaceVariant)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            key: ValueKey(keyName),
            textAlign: TextAlign.end,
            style: TextStyle(color: color, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.order, required this.branch});
  final PickupOrder order;
  final String branch;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.primaryContainer,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        const Text(
          'Mã đơn · đưa cho nhân viên khi nhận',
          style: TextStyle(color: AppColors.primaryFixed, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          order.code,
          key: const ValueKey('pickup-code'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 32,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '$branch · lấy lúc ${hourMinute(order.slotStart)} ngày ${order.slotStart.day.toString().padLeft(2, '0')}/${order.slotStart.month.toString().padLeft(2, '0')}',
          key: const ValueKey('pickup-when'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.pickup,
    required this.order,
    required this.onPay,
    required this.onCancel,
  });
  final PickupController pickup;
  final PickupOrder order;
  final VoidCallback onPay, onCancel;

  @override
  Widget build(BuildContext context) {
    final due = order.paymentDueAt;
    final left = due?.difference(pickup.now);
    final attempt = pickup.attempts[order.id];
    final countdown = left == null
        ? null
        : left.isNegative
        ? 'Đã hết hạn'
        : '${left.inMinutes.toString().padLeft(2, '0')}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.secondaryContainer, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Thanh toán để giữ chỗ',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              if (countdown != null)
                Text(
                  countdown,
                  key: const ValueKey('pickup-countdown'),
                  style: const TextStyle(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'SpaceGrotesk',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Số tiền: ${formatVnd(order.total)}. Quá hạn mà chưa thanh toán, đơn tự hủy và khung giờ được trả lại.',
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if (attempt != null &&
              attempt.state == PickupAttemptState.pending &&
              attempt.qrContent != null) ...[
            const SizedBox(height: 12),
            Center(
              child: QrImageView(
                key: const ValueKey('pickup-qr'),
                data: attempt.qrContent!,
                size: 180,
                backgroundColor: Colors.white,
              ),
            ),
            if (attempt.testOnly)
              Container(
                key: const ValueKey('pickup-qr-test'),
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'MÃ QR THỬ NGHIỆM, chỉ để test. Quét bằng app ngân hàng sẽ không chuyển tiền thật.',
                  style: TextStyle(
                    color: AppColors.onErrorContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'Chuyển tiền xong, bấm "Kiểm tra thanh toán". Đơn chỉ được tính là đã thanh toán khi hệ thống xác nhận.',
              style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
            ),
          ],
          // A pending attempt without a bank QR (the server did not give one): the checkout link is a web page, never a QR.
          if (attempt != null &&
              attempt.state == PickupAttemptState.pending &&
              attempt.qrContent == null &&
              attempt.paymentUrl != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const ValueKey('pickup-pay-link'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Đơn này chưa có mã QR để quét bằng app ngân hàng. Mở liên kết thanh toán PayOS dưới đây bằng trình duyệt, rồi chuyển tiền theo hướng dẫn trên trang.',
                    style: TextStyle(
                      color: AppColors.onSurfaceVariant,
                      height: 1.4,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    attempt.paymentUrl!,
                    key: const ValueKey('pickup-pay-url'),
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  OutlinedButton(
                    key: const ValueKey('pickup-copy-link'),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: attempt.paymentUrl!),
                      );
                      if (context.mounted) {
                        showCustomerMessage(
                          context,
                          'Đã sao chép liên kết thanh toán.',
                        );
                      }
                    },
                    child: const Text('Sao chép liên kết'),
                  ),
                ],
              ),
            ),
          ],
          if (attempt != null && attempt.state == PickupAttemptState.failed)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Thanh toán không thành công. Bạn có thể tạo lại mã nếu còn thời gian giữ chỗ.',
                key: ValueKey('pickup-pay-failed'),
                style: TextStyle(color: AppColors.error),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const ValueKey('pickup-pay'),
                  onPressed: pickup.paying || !pickup.capabilities.pay
                      ? null
                      : onPay,
                  child: pickup.paying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : Text(
                          attempt?.state == PickupAttemptState.pending
                              ? 'Hiện lại mã'
                              : 'Thanh toán bằng QR',
                        ),
                ),
              ),
              if (attempt != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  key: const ValueKey('pickup-check-payment'),
                  onPressed: () => pickup.checkPayment(order.id),
                  child: const Text('Kiểm tra thanh toán'),
                ),
              ],
            ],
          ),
          if (!pickup.capabilities.pay)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Thanh toán đặt trước chưa mở ở bản này.',
                style: TextStyle(color: AppColors.outline, fontSize: 12),
              ),
            ),
          if (order.canCancel && pickup.capabilities.cancel)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('pickup-cancel'),
                onPressed: onCancel,
                child: const Text('Hủy đơn chưa thanh toán'),
              ),
            ),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: AppColors.primary, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4)),
        ),
      ],
    ),
  );
}

class _Lines extends StatelessWidget {
  const _Lines({required this.order});
  final PickupOrder order;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.surfaceContainerHighest),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Món đã đặt', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final line in order.lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${line.quantity}× ${line.name}'),
                      if (line.optionLabels.isNotEmpty)
                        Text(
                          line.optionLabels.join(' · '),
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(formatVnd(line.total)),
              ],
            ),
          ),
        const Divider(),
        if (order.discount > 0) ...[
          Row(
            children: [
              const Expanded(child: Text('Tạm tính')),
              Text(formatVnd(order.subtotal)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  order.promotionCode?.isNotEmpty ?? false
                      ? 'Voucher ${order.promotionCode}'
                      : 'Voucher',
                  style: const TextStyle(color: AppColors.primary),
                ),
              ),
              Text(
                '-${formatVnd(order.discount)}',
                key: const ValueKey('pickup-discount'),
                style: const TextStyle(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tổng cộng',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              formatVnd(order.total),
              key: const ValueKey('pickup-total'),
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        if (order.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Ghi chú: ${order.note}',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
    ),
  );
}

/// Demo only: plays the test bank and the shop so every state can be seen. It does not exist in Main-API mode.
class _DemoDriver extends StatelessWidget {
  const _DemoDriver({required this.demo, required this.order});
  final DemoPickupRepository demo;
  final PickupOrder order;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('pickup-demo-driver'),
    margin: const EdgeInsets.only(top: 14),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DemoBadge(label: 'DEMO · giả lập ngân hàng và quán'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              key: const ValueKey('demo-confirm-payment'),
              onPressed: () => demo.confirmPayment(order.id),
              child: const Text('Ngân hàng xác nhận (thử)'),
            ),
            OutlinedButton(
              key: const ValueKey('demo-fail-payment'),
              onPressed: () => demo.failPayment(order.id),
              child: const Text('Thanh toán lỗi'),
            ),
            OutlinedButton(
              key: const ValueKey('demo-expire'),
              onPressed: () => demo.expireNow(order.id),
              child: const Text('Hết hạn giữ chỗ'),
            ),
            OutlinedButton(
              key: const ValueKey('demo-advance'),
              onPressed: () => demo.advance(order.id),
              child: const Text('Quán chuyển bước'),
            ),
            OutlinedButton(
              key: const ValueKey('demo-no-show'),
              onPressed: () => demo.markNoShow(order.id),
              child: const Text('Quá giờ không đến'),
            ),
          ],
        ),
      ],
    ),
  );
}
