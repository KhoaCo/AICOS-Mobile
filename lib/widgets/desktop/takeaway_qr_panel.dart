import 'dart:async';

import 'package:flutter/material.dart';

import '../../desktop/desktop_takeaway_qr.dart';
import '../../models/main_operations.dart';
import '../../repositories/main_takeaway_qr_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../billing/payment_checkout_qr.dart';

/// The payOS QR of a takeaway order while it waits for the customer, ended badly or could not be told. The bank QR is drawn only when the
/// Backend returned a well-formed VietQR for exactly this amount; a payment page link is never drawn as a bank QR. The panel asks the Backend
/// (which asks payOS) every few seconds; only the Backend's answer ever marks the order paid. Leaving the order does not cancel the QR.
class TakeawayQrPanel extends StatefulWidget {
  const TakeawayQrPanel({required this.qr, required this.order, super.key});
  final DesktopTakeawayQr qr;
  final MainOrder order;

  @override
  State<TakeawayQrPanel> createState() => _TakeawayQrPanelState();
}

class _TakeawayQrPanelState extends State<TakeawayQrPanel> {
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
      if (mounted && foreground) unawaited(widget.qr.poll(widget.order.id));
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
          'Khách sẽ không thanh toán bằng QR này được nữa. Hệ thống kiểm tra với payOS và chỉ hủy khi chưa có tiền về. Sau đó bạn thu tiền mặt hoặc chuyển khoản.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Giữ QR'),
          ),
          FilledButton(
            key: const Key('takeaway-qr-cancel-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hủy QR'),
          ),
        ],
      ),
    );
    if (ok == true) await widget.qr.cancel(widget.order.id);
  }

  String _headline(MainTakeawayQrRepository repo) => switch (repo.state) {
    'Creating' => 'Đang tạo QR payOS…',
    'Pending' => 'Đang chờ khách thanh toán bằng QR',
    'Failed' => 'payOS báo lần tạo QR này thất bại',
    _ => 'Chưa biết kết quả của QR',
  };

  @override
  Widget build(BuildContext context) {
    final qr = widget.qr;
    final repo = qr.of(widget.order.id);
    if (repo == null) return const SizedBox.shrink();
    final attempt = repo.snapshot?['attempt'];
    final expires = attempt is Map
        ? DateTime.tryParse('${attempt['expiresAtUtc']}')?.toLocal()
        : null;
    final expired =
        repo.state == 'Pending' &&
        expires != null &&
        expires.isBefore(DateTime.now());
    final bank = repo.bankQrPayload;
    final waiting = repo.state == 'Pending';
    return Container(
      key: const Key('takeaway-qr-panel'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _headline(repo),
            key: const Key('takeaway-qr-state'),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.onSecondaryContainer,
            ),
          ),
          if (repo.snapshot?['amount'] case final int amount)
            Text(
              formatVnd(amount),
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          if (waiting && expires != null)
            Text(
              expired
                  ? 'QR đã hết hạn lúc ${mainTime(expires)}.'
                  : 'QR hết hạn lúc ${mainTime(expires)}.',
              key: const Key('takeaway-qr-expiry'),
              style: const TextStyle(fontSize: 12),
            ),
          if (repo.busy && !qr.polling)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          const SizedBox(height: 8),
          if (waiting && expired)
            const Text(
              'QR này không quét được nữa. Hủy QR để xóa nó, rồi thu tiền mặt hoặc chuyển khoản. Cho đến khi hủy, đơn vẫn bị QR này giữ.',
              key: Key('takeaway-qr-expired'),
            )
          else if (waiting && bank != null) ...[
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
              key: Key('takeaway-qr-bank-note'),
              style: TextStyle(fontSize: 12),
            ),
          ] else if (waiting)
            const Text(
              'Chưa có QR ngân hàng cho giao dịch này, nên không vẽ mã. Đối soát với payOS hoặc hủy QR.',
              key: Key('takeaway-qr-no-bank'),
            )
          else if (repo.state == 'Failed')
            const Text(
              'Lần này không có QR để quét. Có thể thu tiền mặt hoặc chuyển khoản. Nếu khách nói đã chuyển tiền, bấm "Đối soát với payOS" trước.',
              key: Key('takeaway-qr-failed'),
            ),
          if (repo.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                repo.error!,
                key: const Key('takeaway-qr-error'),
                style: const TextStyle(color: AppColors.error),
              ),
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
              OutlinedButton(
                key: const Key('takeaway-qr-refresh'),
                onPressed: repo.busy ? null : () => qr.refresh(widget.order.id),
                child: const Text('Kiểm tra lại'),
              ),
              if (repo.snapshot?['attempt'] != null)
                OutlinedButton(
                  key: const Key('takeaway-qr-query'),
                  onPressed: repo.busy ? null : () => qr.query(widget.order.id),
                  child: const Text('Đối soát với payOS'),
                ),
              if (repo.canCancelQr)
                OutlinedButton(
                  key: const Key('takeaway-qr-cancel'),
                  onPressed: _cancel,
                  child: const Text('Hủy QR'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
