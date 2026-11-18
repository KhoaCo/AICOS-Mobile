import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/session_discount.dart';

class SessionDiscountForm extends StatefulWidget {
  const SessionDiscountForm({
    required this.view,
    required this.onSubmit,
    this.enabled = true,
    super.key,
  });
  final SessionDiscount view;
  final bool enabled;
  final Future<void> Function(String mode, num value, String reason) onSubmit;

  @override
  State<SessionDiscountForm> createState() => _SessionDiscountFormState();
}

class _SessionDiscountFormState extends State<SessionDiscountForm> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  late String _mode;

  @override
  void initState() {
    super.initState();
    _mode = widget.view.mode == 'PERCENT' ? 'PERCENT' : 'AMOUNT';
    final value = widget.view.value;
    if (value != null) {
      _amount.text = _mode == 'AMOUNT'
          ? value.toInt().toString()
          : value.toString();
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  num? _value(String text) => num.tryParse(text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Giá trị mới thay thế giảm giá cũ, không cộng thêm. Nhập 0 để gỡ giảm giá. Không cộng dồn khuyến mãi hoặc giảm tổng Bill về 0đ.',
        ),
        const SizedBox(height: 16),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'AMOUNT', label: Text('Số tiền (đ)')),
            ButtonSegment(value: 'PERCENT', label: Text('Phần trăm (%)')),
          ],
          selected: {_mode},
          onSelectionChanged: !widget.enabled
              ? null
              : (value) => setState(() {
                  _mode = value.single;
                  _amount.clear();
                }),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _amount,
          enabled: widget.enabled,
          keyboardType: TextInputType.numberWithOptions(
            decimal: _mode == 'PERCENT',
          ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          decoration: InputDecoration(
            labelText: 'Mức giảm',
            suffixText: _mode == 'AMOUNT' ? 'đ' : '%',
          ),
          validator: (text) {
            final input = text?.trim() ?? '';
            final value = _value(input);
            final pattern = _mode == 'AMOUNT'
                ? RegExp(r'^\d+$')
                : RegExp(r'^\d+([.,]\d{1,2})?$');
            if (!pattern.hasMatch(input) ||
                value == null ||
                !value.isFinite ||
                value < 0 ||
                _mode == 'AMOUNT' && value >= widget.view.subtotal ||
                _mode == 'PERCENT' && value >= 100) {
              return _mode == 'AMOUNT'
                  ? 'Nhập số đồng nhỏ hơn tạm tính.'
                  : 'Nhập từ 0 đến dưới 100%, tối đa 2 số lẻ.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _reason,
          enabled: widget.enabled,
          minLines: 2,
          maxLines: 4,
          maxLength: 250,
          decoration: const InputDecoration(
            labelText: 'Lý do giảm / gỡ giảm giá',
            hintText: 'Ví dụ: Khách hàng thân thiết',
          ),
          validator: (value) => (value?.trim().length ?? 0) < 5
              ? 'Nhập lý do tối thiểu 5 ký tự.'
              : null,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: !widget.enabled
              ? null
              : () async {
                  if (_form.currentState!.validate()) {
                    await widget.onSubmit(
                      _mode,
                      _value(_amount.text)!,
                      _reason.text.trim(),
                    );
                  }
                },
          icon: const Icon(Icons.save_outlined),
          label: const Text('Lưu giảm giá'),
        ),
      ],
    ),
  );
}
