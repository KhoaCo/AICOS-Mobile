import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/main_cash_payment.dart';
import '../../models/main_operations.dart';
import '../create_order/customization_options.dart';

class MainCashPaymentDialog extends StatefulWidget {
  const MainCashPaymentDialog({required this.order, super.key});
  final MainOrder order;
  @override
  State<MainCashPaymentDialog> createState() => _MainCashPaymentDialogState();
}

class _MainCashPaymentDialogState extends State<MainCashPaymentDialog> {
  late final _tendered = TextEditingController(text: '${widget.order.amount}');
  bool _received = false;
  int get _amount => int.tryParse(_tendered.text) ?? 0;
  bool get _valid => _amount >= widget.order.amount && _amount <= 100000000;
  @override
  void dispose() {
    _tendered.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nhận tiền mặt'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.order.code),
          Text('Cần thu: ${formatOrderMoney(widget.order.amount)}'),
          const SizedBox(height: 12),
          TextField(
            controller: _tendered,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(9),
            ],
            decoration: InputDecoration(
              labelText: 'Tiền khách đưa',
              suffixText: 'đ',
              errorText: _valid
                  ? null
                  : 'Nhập đủ số tiền, tối đa 100.000.000đ.',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          Text(
            'Tiền thừa: ${formatOrderMoney(_valid ? _amount - widget.order.amount : 0)}',
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tôi đã nhận đủ tiền mặt từ khách'),
            value: _received,
            onChanged: (value) => setState(() => _received = value == true),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Quay lại'),
      ),
      FilledButton(
        onPressed: _valid && _received
            ? () => Navigator.pop(context, _amount)
            : null,
        child: const Text('Xác nhận đã nhận tiền'),
      ),
    ],
  );
}

Future<bool> confirmCashRetry(
  BuildContext context,
  MainCashAttempt attempt,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kiểm tra xác nhận trước'),
        content: Text(
          'Gửi lại cùng xác nhận ${formatOrderMoney(attempt.amount)}, '
          'tiền khách đưa ${formatOrderMoney(attempt.tendered)}. Không thu thêm tiền từ khách.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Gửi lại xác nhận'),
          ),
        ],
      ),
    ) ==
    true;
