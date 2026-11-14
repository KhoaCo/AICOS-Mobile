import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/display_formatters.dart';

class CashierShiftMoneyForm extends StatefulWidget {
  const CashierShiftMoneyForm({
    required this.closing,
    this.expected,
    super.key,
  });
  final bool closing;
  final int? expected;
  @override
  State<CashierShiftMoneyForm> createState() => _MoneyFormState();
}

class _MoneyFormState extends State<CashierShiftMoneyForm> {
  final _cash = TextEditingController(), _note = TextEditingController();
  bool _confirmed = false;
  @override
  void dispose() {
    _cash.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cash = int.tryParse(_cash.text);
    final difference = cash == null || widget.expected == null
        ? null
        : cash - widget.expected!;
    final valid =
        cash != null &&
        cash <= 1000000000 &&
        _confirmed &&
        (!widget.closing || difference == 0 || _note.text.trim().isNotEmpty);
    return Material(
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.closing ? 'Kết ca và đối soát' : 'Mở ca thu ngân',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (widget.expected != null)
                  Text('Tiền mặt dự kiến: ${formatVnd(widget.expected!)}'),
                TextField(
                  controller: _cash,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: InputDecoration(
                    labelText: widget.closing
                        ? 'Tiền mặt thực tế kiểm đếm'
                        : 'Tiền mặt đầu ca',
                    suffixText: 'đ',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (difference != null)
                  Text(
                    difference == 0
                        ? 'Khớp tiền'
                        : '${difference > 0 ? 'Thừa' : 'Thiếu'}: ${formatVnd(difference.abs())}',
                  ),
                TextField(
                  controller: _note,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Ghi chú / lý do chênh lệch',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _confirmed,
                  onChanged: (v) => setState(() => _confirmed = v == true),
                  title: Text(
                    widget.closing
                        ? 'Tôi đã kiểm đếm tiền thực tế'
                        : 'Tôi xác nhận tiền đầu ca',
                  ),
                ),
                FilledButton(
                  onPressed: valid
                      ? () => Navigator.pop(context, (cash, _note.text.trim()))
                      : null,
                  child: Text(
                    widget.closing ? 'XÁC NHẬN KẾT CA' : 'XÁC NHẬN MỞ CA',
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Quay lại'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
