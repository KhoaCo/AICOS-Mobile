import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/display_formatters.dart';

/// The cashier checks the bank app and confirms how much arrived; Backend records a bank transfer on the Bill (no cash drawer).
class TransferConfirmForm extends StatefulWidget {
  const TransferConfirmForm({
    required this.amount,
    required this.onConfirm,
    super.key,
  });
  final int amount;
  final ValueChanged<int> onConfirm;
  @override
  State<TransferConfirmForm> createState() => _TransferConfirmFormState();
}

class _TransferConfirmFormState extends State<TransferConfirmForm> {
  late final _input = TextEditingController(text: '${widget.amount}');
  bool _seen = false, _submitted = false;
  int? get _received => int.tryParse(_input.text);
  bool get _enough =>
      _received != null &&
      _received! >= widget.amount &&
      _received! <= 100000000;
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Chuyển khoản · Tổng thanh toán: ${formatVnd(widget.amount)}'),
      const SizedBox(height: 8),
      const Text(
        'Mở ứng dụng ngân hàng, kiểm tra khoản tiền khách vừa chuyển (đúng nội dung và số tiền) rồi nhập số tiền đã nhận.',
        style: TextStyle(fontSize: 12),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _input,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(9),
        ],
        style: const TextStyle(
          fontFamily: 'SpaceGrotesk',
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          labelText: 'Số tiền đã nhận',
          suffixText: 'đ',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 8),
      Text(
        _enough
            ? (_received! > widget.amount
                  ? 'Khách chuyển dư ${formatVnd(_received! - widget.amount)}: hoàn phần dư ngoài hệ thống; Bill chỉ ghi nhận tổng thanh toán.'
                  : 'Đủ tiền.')
            : _received != null && _received! > 100000000
            ? 'Số tiền vượt giới hạn 100.000.000đ.'
            : 'Chưa đủ tiền, chưa thể xác nhận.',
        style: const TextStyle(fontSize: 12),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _seen,
        onChanged: (v) => setState(() => _seen = v == true),
        title: const Text('Tôi đã thấy tiền trong ứng dụng ngân hàng'),
        controlAffinity: ListTileControlAffinity.leading,
      ),
      const SizedBox(height: 12),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: _enough && _seen && !_submitted
            ? () {
                setState(() => _submitted = true);
                widget.onConfirm(_received!);
              }
            : null,
        icon: const Icon(Icons.account_balance_outlined),
        label: const Text('Xác nhận đã nhận chuyển khoản'),
      ),
    ],
  );
}
