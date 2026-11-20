import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../repositories/main_session_bill_repository.dart';
import '../utils/display_formatters.dart';
import '../widgets/billing/bill_page_header.dart';
import '../widgets/billing/session_bill_backend_panel.dart';
import '../widgets/billing/payment_checkout_qr.dart';
import '../widgets/serving/operational_refresh_scope.dart';

/// Polls financial truth; it never confirms QR or closes a table session.
class SessionQrPaymentScreen extends StatefulWidget {
  const SessionQrPaymentScreen({required this.repository, super.key});
  final MainSessionBillRepository repository;

  @override
  State<SessionQrPaymentScreen> createState() => _SessionQrPaymentState();
}

class _SessionQrPaymentState extends State<SessionQrPaymentScreen> {
  bool get _busy => widget.repository.loading || widget.repository.sending;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() => _run(widget.repository.refresh);
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => OperationalRefreshScope(
    enabled: () => !_busy && widget.repository.bill?.paid != true,
    onRefresh: _refresh,
    child: AnimatedBuilder(
      animation: widget.repository,
      builder: (context, _) {
        final bill = widget.repository.bill;
        return Scaffold(
          appBar: const BillPageHeader(title: 'Thanh toán QR'),
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const Icon(Icons.qr_code_2, size: 64),
                const SizedBox(height: 12),
                Text(
                  bill?.label ?? 'Chưa xác minh giao dịch',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                SelectableText('Phiên: ${widget.repository.sessionId}'),
                if (bill != null)
                  Text(
                    'Tổng thanh toán: ${formatVnd(bill.total)}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                const SizedBox(height: 12),
                const Text(
                  'Chỉ Backend xác nhận tiền đã nhận. Tải lại hoặc quay về hóa đơn không tạo giao dịch mới.',
                ),
                if (bill?.paid == true)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Backend đã xác minh thanh toán. Phiên bàn chưa tự đóng.',
                    ),
                  ),
                SessionBillBackendPanel(
                  repository: widget.repository,
                  onRefresh: _busy ? null : _refresh,
                  onRetry: null,
                  onClose: null,
                  showClose: false,
                ),
                if (bill?.effectiveQrProvider == 'PayOS' &&
                    bill?.pending == true &&
                    bill?.needsReconciliation == false &&
                    bill?.payment?.checkoutUrl != null) ...[
                  PaymentCheckoutQr(
                    data: bill!.payment!.checkoutUrl!,
                    semanticsLabel: 'Quét để mở trang thanh toán payOS',
                  ),
                  const Text(
                    'QR mở trang thanh toán payOS. Kiểm tra tài khoản nhận và số tiền trước khi chuyển.',
                  ),
                ],
                if (bill?.payment?.providerCode == 'PayOS' &&
                    bill?.paid != true)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _run(widget.repository.queryQrProvider),
                    child: const Text('Đối soát với payOS'),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : () => Navigator.pop(context),
                  child: const Text('Quay lại hóa đơn'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
