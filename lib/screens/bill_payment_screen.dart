import 'package:flutter/material.dart';
import '../models/authentication_models.dart';
import '../utils/display_formatters.dart';
import '../widgets/billing/bill_page_header.dart';
import '../widgets/billing/cash_collection_form.dart';
import '../widgets/billing/payment_method_sheet.dart';
import '../widgets/billing/transfer_confirm_form.dart';

/// Collects a choice only; the owning repository submits and verifies payment.
class BillPaymentScreen extends StatefulWidget {
  const BillPaymentScreen({
    required this.amount,
    required this.title,
    required this.reference,
    required this.precheck,
    this.qrAvailable = false,
    this.transferAvailable = false,
    this.initialMethod = PaymentMethod.cash,
    this.takeaway = false,
    this.testProvider = false,
    this.statusLabel,
    super.key,
  });
  final int amount;
  final String title, reference;
  final String? statusLabel;
  final Future<bool> Function() precheck;
  final bool qrAvailable, takeaway, testProvider, transferAvailable;
  final PaymentMethod initialMethod;

  @override
  State<BillPaymentScreen> createState() => _BillPaymentScreenState();
}

class _BillPaymentScreenState extends State<BillPaymentScreen> {
  late PaymentMethod _method;
  bool _checking = false, _allowed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _method = widget.qrAvailable ? widget.initialMethod : PaymentMethod.cash;
    if (_method == PaymentMethod.cash) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _method == PaymentMethod.cash) _check();
      });
    }
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _allowed = false;
      _error = null;
    });
    try {
      final allowed = await widget.precheck();
      if (!mounted) return;
      setState(() {
        _allowed = allowed;
        if (!allowed) {
          _error =
              'Chưa đủ điều kiện thu tiền mặt. Kiểm tra ca và hóa đơn rồi thử lại.';
        }
      });
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AuthenticationException
              ? error.message
              : 'Không kiểm tra được điều kiện thu tiền. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const BillPageHeader(title: 'Thanh toán hóa đơn'),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SelectableText(widget.reference),
                  if (widget.statusLabel != null)
                    Text('Thanh toán: ${widget.statusLabel}'),
                  const SizedBox(height: 12),
                  Text(
                    'Tổng thanh toán: ${formatVnd(widget.amount)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Chọn phương thức thanh toán',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final method in PaymentMethod.values.where(
            (m) => m != PaymentMethod.transfer || widget.transferAvailable,
          ))
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: _method == method
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).dividerColor,
                ),
              ),
              child: ListTile(
                selected: _method == method,
                enabled:
                    !_checking &&
                    (method != PaymentMethod.qr || widget.qrAvailable),
                leading: Icon(switch (method) {
                  PaymentMethod.cash => Icons.payments_outlined,
                  PaymentMethod.qr => Icons.qr_code_2,
                  PaymentMethod.transfer => Icons.account_balance_outlined,
                }),
                title: Text(switch (method) {
                  PaymentMethod.cash => 'Tiền mặt (Cash)',
                  PaymentMethod.qr => 'QR Pay',
                  PaymentMethod.transfer => 'Chuyển khoản (thu ngân xác nhận)',
                }),
                subtitle: method == PaymentMethod.qr && !widget.qrAvailable
                    ? const Text('QR chưa được bật cho hóa đơn này')
                    : null,
                trailing: Icon(
                  _method == method
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                onTap: () {
                  if (_method == method) return;
                  setState(() {
                    _method = method;
                    _allowed = false;
                    _error = null;
                  });
                  if (method == PaymentMethod.cash) _check();
                },
              ),
            ),
          const SizedBox(height: 20),
          if (_checking) const LinearProgressIndicator(),
          if (_method == PaymentMethod.cash && _error != null) ...[
            Text(_error!),
            TextButton(
              onPressed: _checking ? null : _check,
              child: const Text('Thử lại'),
            ),
          ],
          if (_method == PaymentMethod.cash && _allowed && !_checking)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: CashCollectionForm(
                  amount: widget.amount,
                  embedded: true,
                  orderStyle: widget.takeaway,
                  scopeLabel: widget.takeaway
                      ? 'Chỉ thu tiền đơn mang về này. Hệ thống xác minh kết quả.'
                      : 'Thu toàn bộ hóa đơn phiên bàn. Thanh toán không tự đóng phiên.',
                  onConfirm: (amount) => Navigator.pop(
                    context,
                    PaymentSelection(
                      method: PaymentMethod.cash,
                      cashReceived: amount,
                    ),
                  ),
                ),
              ),
            ),
          if (_method == PaymentMethod.transfer)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: TransferConfirmForm(
                  amount: widget.amount,
                  onConfirm: (amount) => Navigator.pop(
                    context,
                    PaymentSelection(
                      method: PaymentMethod.transfer,
                      cashReceived: amount,
                    ),
                  ),
                ),
              ),
            ),
          if (_method == PaymentMethod.qr) ...[
            if (widget.testProvider)
              const Text('QR mô phỏng (Mock), không phải QR ngân hàng thật.'),
            const Text(
              'QR chỉ được ghi nhận đã thanh toán sau khi hệ thống xác minh. Không xác nhận nhận tiền trên Mobile.',
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: widget.qrAvailable
                  ? () => Navigator.pop(
                      context,
                      const PaymentSelection(method: PaymentMethod.qr),
                    )
                  : null,
              icon: const Icon(Icons.qr_code_2),
              label: Text(
                widget.takeaway ? 'Mở màn QR đơn mang về' : 'Tạo giao dịch QR',
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    ),
  );
}
