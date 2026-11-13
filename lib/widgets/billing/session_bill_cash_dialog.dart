import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/display_formatters.dart';

class SessionBillCashDialog extends StatefulWidget {
  const SessionBillCashDialog({required this.amount, super.key});
  final int amount;
  @override
  State<SessionBillCashDialog> createState() => _SessionBillCashDialogState();
}

class _SessionBillCashDialogState extends State<SessionBillCashDialog> {
  final _input = TextEditingController();
  bool _received = false;
  int? get _tendered => int.tryParse(_input.text);
  bool get _valid =>
      _received &&
      _tendered != null &&
      _tendered! >= widget.amount &&
      _tendered! <= 100000000;
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Xác nhận nhận tiền mặt'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Tổng hóa đơn: ${formatVnd(widget.amount)}'),
          const SizedBox(height: 12),
          TextField(
            controller: _input,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Tiền khách đã đưa (đ)',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (_tendered != null && _tendered! >= widget.amount)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Tiền trả lại: ${formatVnd(_tendered! - widget.amount)}',
              ),
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _received,
            onChanged: (value) => setState(() => _received = value == true),
            title: const Text('Tôi đã nhận đủ tiền từ khách'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const Text(
            'Thao tác này ghi nhận tiền cho toàn bộ hóa đơn phiên bàn.',
            style: TextStyle(fontSize: 11),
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
        onPressed: _valid ? () => Navigator.pop(context, _tendered) : null,
        child: const Text('Xác nhận đã nhận tiền'),
      ),
    ],
  );
}
