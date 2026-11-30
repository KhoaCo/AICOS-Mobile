import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

/// [transfer]: a bank transfer the cashier confirmed in the bank app (Bill only).
enum PaymentMethod { cash, qr, transfer }

class PaymentSelection {
  const PaymentSelection({required this.method, this.cashReceived});

  final PaymentMethod method;
  final int? cashReceived;
}

class PaymentMethodSheet extends StatefulWidget {
  const PaymentMethodSheet({required this.order, super.key});

  final TableOrderRound order;

  @override
  State<PaymentMethodSheet> createState() => _PaymentMethodSheetState();
}

class _PaymentMethodSheetState extends State<PaymentMethodSheet> {
  final _cashController = TextEditingController();
  var _method = PaymentMethod.cash;

  int get _cashReceived =>
      int.tryParse(_cashController.text.replaceAll(RegExp(r'\D'), '')) ?? 0;

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enoughCash = _cashReceived >= widget.order.amount;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Xác nhận thanh toán',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${widget.order.code} · ${_money(widget.order.amount)}',
              style: const TextStyle(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            SegmentedButton<PaymentMethod>(
              segments: const [
                ButtonSegment(
                  value: PaymentMethod.cash,
                  icon: Icon(Icons.payments_outlined),
                  label: Text('Tiền mặt'),
                ),
                ButtonSegment(
                  value: PaymentMethod.qr,
                  icon: Icon(Icons.qr_code_2),
                  label: Text('QR'),
                ),
              ],
              selected: {_method},
              onSelectionChanged: (value) {
                setState(() => _method = value.first);
              },
            ),
            const SizedBox(height: 14),
            if (_method == PaymentMethod.cash) ...[
              TextField(
                controller: _cashController,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Tiền khách đưa',
                  suffixText: 'đ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                enoughCash
                    ? 'Tiền thừa: ${_money(_cashReceived - widget.order.amount)}'
                    : 'Số tiền nhận chưa đủ.',
                style: TextStyle(
                  color: enoughCash ? AppColors.tertiary : AppColors.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ] else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.secondaryFixed.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Tạo yêu cầu QR chỉ chuyển bill sang Chờ xác nhận. Thu ngân phải kiểm tra giao dịch và xác nhận tiền đã vào trước khi đánh dấu Đã thanh toán.',
                  style: TextStyle(fontSize: 11, height: 1.4),
                ),
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _method == PaymentMethod.cash && !enoughCash
                    ? null
                    : () => Navigator.pop(
                        context,
                        PaymentSelection(
                          method: _method,
                          cashReceived: _method == PaymentMethod.cash
                              ? _cashReceived
                              : null,
                        ),
                      ),
                child: Text(
                  _method == PaymentMethod.cash
                      ? 'Xác nhận đã nhận tiền'
                      : 'Tạo yêu cầu thanh toán QR',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _money(int value) =>
      '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
}
