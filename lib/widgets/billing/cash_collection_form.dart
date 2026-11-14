import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/display_formatters.dart';

class CashCollectionForm extends StatefulWidget {
  const CashCollectionForm({
    required this.amount,
    required this.scopeLabel,
    this.billCode,
    this.orderStyle = false,
    super.key,
  });
  final int amount;
  final String scopeLabel;
  final String? billCode;
  final bool orderStyle;
  @override
  State<CashCollectionForm> createState() => _CashCollectionFormState();
}

class _CashCollectionFormState extends State<CashCollectionForm> {
  late final _input = TextEditingController(text: '${widget.amount}');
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
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    child: SafeArea(
      top: false,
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
                'Thanh toán hóa đơn',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (widget.billCode != null) SelectableText(widget.billCode!),
              Text('Tiền mặt · Tổng thanh toán: ${formatVnd(widget.amount)}'),
              const SizedBox(height: 12),
              TextField(
                controller: _input,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(9),
                ],
                decoration: const InputDecoration(
                  labelText: 'Tiền khách đưa',
                  suffixText: 'đ',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final amount in {
                    widget.amount,
                    for (final step in [50000, 100000, 200000])
                      ((widget.amount + step - 1) ~/ step) * step,
                  }.where((n) => n <= 100000000))
                    ActionChip(
                      label: Text(
                        amount == widget.amount ? 'Đưa đủ' : formatVnd(amount),
                      ),
                      onPressed: () => setState(() => _input.text = '$amount'),
                    ),
                ],
              ),
              if (_tendered != null && _tendered! >= widget.amount)
                Text(
                  '${widget.orderStyle ? 'Tiền thừa' : 'Tiền trả lại'}: ${formatVnd(_tendered! - widget.amount)}',
                ),
              if (_tendered == null || _tendered! < widget.amount)
                const Text('Tiền khách đưa chưa đủ để xác nhận.'),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _received,
                onChanged: (v) => setState(() => _received = v == true),
                title: Text(
                  widget.orderStyle
                      ? 'Tôi đã nhận đủ tiền mặt từ khách'
                      : 'Tôi đã nhận đủ tiền từ khách',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              Text(widget.scopeLabel, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _valid
                    ? () => Navigator.pop(context, _tendered)
                    : null,
                child: const Column(
                  children: [
                    Text('Xác nhận đã nhận tiền'),
                    Text('Xuống bill', style: TextStyle(fontSize: 11)),
                  ],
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
