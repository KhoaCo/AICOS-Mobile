import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/session_backend_bill.dart';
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

  Future<void> _confirmCancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy QR payOS?'),
        content: const Text(
          'Khách sẽ không thể thanh toán bằng QR này nữa. Hệ thống kiểm tra với payOS và chỉ hủy khi chưa có tiền về. Sau đó bạn thu tiền mặt cho hóa đơn này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ QR'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hủy QR'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(widget.repository.cancelQr);
    if (mounted && widget.repository.bill?.payment?.released == true) {
      Navigator.pop(context);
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
                _StatusPill(bill: bill),
                const SizedBox(height: 16),
                if (bill != null)
                  Center(
                    child: Text(
                      formatVnd(bill.total),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                if (bill?.effectiveQrProvider == 'PayOS' &&
                    bill?.pending == true &&
                    bill?.needsReconciliation == false) ...[
                  const SizedBox(height: 12),
                  if (bill?.payment?.qrExpired == true)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'QR này đã hết hạn nên không quét được nữa. Bấm "Hủy QR, thu tiền mặt" để xóa QR cũ, rồi thu tiền mặt, chuyển khoản hoặc tạo QR mới.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else if (bill?.payment?.verifiedBankQr case final String bank)
                    _QrCard(
                      qr: bank,
                      semanticsLabel:
                          'Quét bằng ứng dụng ngân hàng để chuyển khoản qua payOS',
                      note:
                          'Quét bằng ứng dụng ngân hàng. Kiểm tra đúng tài khoản nhận, số tiền và nội dung chuyển khoản trước khi xác nhận.',
                      transferContent: _transferContent(bill!),
                    )
                  else if (bill?.payment?.checkoutUrl case final String url)
                    _QrCard(
                      qr: url,
                      semanticsLabel: 'Quét để mở trang thanh toán payOS',
                      note:
                          'Chưa có QR ngân hàng cho giao dịch này. Mã trên chỉ mở trang thanh toán payOS, không phải QR để quét trực tiếp bằng ứng dụng ngân hàng.',
                      transferContent: null,
                    ),
                ],
                if (bill?.paid == true)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Hệ thống đã xác minh thanh toán. Phiên bàn chưa tự đóng.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 8),
                SessionBillBackendPanel(
                  repository: widget.repository,
                  onRefresh: _busy ? null : _refresh,
                  onRetry: null,
                  onClose: null,
                  showClose: false,
                  showQr: false,
                  compact: true,
                ),
                if (widget.repository.canCancelQr)
                  OutlinedButton.icon(
                    onPressed: _confirmCancel,
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Hủy QR, thu tiền mặt'),
                  ),
                if (bill?.payment?.providerCode == 'PayOS' &&
                    bill?.paid != true &&
                    bill?.payment?.released != true)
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
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    'Chỉ khi hệ thống xác nhận mới tính là đã nhận tiền · Phiên ${shortId(widget.repository.sessionId)}${bill == null ? '' : ' · Bill ${shortId(bill.id)}'}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

String _transferContent(SessionBackendBill bill) {
  final reference = bill.payment!.reference;
  return 'AICOS${reference.substring(reference.length - 4)}';
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.bill});
  final SessionBackendBill? bill;
  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = bill == null
        ? ('Chưa xác minh giao dịch', Colors.grey.shade700, Icons.help_outline)
        : bill!.needsReconciliation
        ? ('Cần đối soát', Colors.red.shade700, Icons.report_problem_outlined)
        : bill!.paid
        ? ('Đã thanh toán', Colors.green.shade700, Icons.check_circle_outline)
        : bill!.payment?.released == true
        ? ('Đã hủy QR', Colors.grey.shade700, Icons.cancel_outlined)
        : bill!.pending
        ? (bill!.label, Colors.orange.shade800, Icons.hourglass_top)
        : (bill!.label, Colors.grey.shade700, Icons.info_outline);
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QrCard extends StatelessWidget {
  const _QrCard({
    required this.qr,
    required this.semanticsLabel,
    required this.note,
    required this.transferContent,
  });
  final String qr, semanticsLabel, note;
  final String? transferContent;
  @override
  Widget build(BuildContext context) => Card(
    semanticContainer: false,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black12),
            ),
            child: PaymentCheckoutQr(data: qr, semanticsLabel: semanticsLabel),
          ),
          if (transferContent != null) ...[
            const SizedBox(height: 12),
            Text(
              'Nội dung chuyển khoản',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            SelectableText(
              transferContent!,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            note,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
