import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../utils/display_formatters.dart';
import '../../theme/app_theme.dart';

class CashCollectionForm extends StatefulWidget {
  const CashCollectionForm({
    required this.amount,
    required this.scopeLabel,
    this.billCode,
    this.orderStyle = false,
    this.embedded = false,
    this.onConfirm,
    super.key,
  });
  final int amount;
  final String scopeLabel;
  final String? billCode;
  final bool orderStyle;
  final bool embedded;
  final ValueChanged<int>? onConfirm;
  @override
  State<CashCollectionForm> createState() => _CashCollectionFormState();
}

class _CashCollectionFormState extends State<CashCollectionForm> {
  late final _input = TextEditingController(text: '${widget.amount}');
  bool _received = false;
  bool _submitted = false;
  int? get _tendered => int.tryParse(_input.text);
  bool get _valid =>
      !_submitted &&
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
  Widget build(BuildContext context) {
    final form = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embedded) ...[
          Text(
            'Thanh toán hóa đơn',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (widget.billCode != null) SelectableText(widget.billCode!),
        ],
        Text('Tiền mặt · Tổng thanh toán: ${formatVnd(widget.amount)}'),
        const SizedBox(height: 20),
        Text(
          'Khách thanh toán',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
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
            labelText: 'Tiền khách đưa',
            suffixText: 'đ',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final amount in {
              widget.amount,
              for (final step in [10000, 50000, 100000])
                ((widget.amount + step - 1) ~/ step) * step,
            }.where((n) => n <= 100000000))
              ChoiceChip(
                label: Text(formatVnd(amount)),
                selected: _tendered == amount,
                onSelected: (_) => setState(() => _input.text = '$amount'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_tendered != null &&
            _tendered! >= widget.amount &&
            _tendered! <= 100000000)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.tertiaryFixed.withValues(alpha: .45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '${widget.orderStyle ? 'Tiền thừa' : 'Tiền trả lại'}: ${formatVnd(_tendered! - widget.amount)}',
              style: const TextStyle(
                color: AppColors.tertiary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          )
        else
          Text(
            _tendered != null && _tendered! > 100000000
                ? 'Số tiền vượt giới hạn 100.000.000đ.'
                : 'Tiền khách đưa chưa đủ để xác nhận.',
          ),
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
        const SizedBox(height: 24),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: _valid
              ? () {
                  setState(() => _submitted = true);
                  if (widget.onConfirm != null) {
                    widget.onConfirm!(_tendered!);
                  } else {
                    Navigator.pop(context, _tendered);
                  }
                }
              : null,
          icon: const Icon(Icons.check),
          label: const Text(
            'Xác nhận đã nhận đủ tiền',
            textAlign: TextAlign.center,
          ),
        ),
        if (!widget.embedded)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Quay lại'),
          ),
      ],
    );
    if (widget.embedded) return form;
    return Material(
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
            child: form,
          ),
        ),
      ),
    );
  }
}
