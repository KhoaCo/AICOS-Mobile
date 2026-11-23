import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/session_discount.dart';
import '../../utils/display_formatters.dart';

/// Quick picks only fill the same inputs the cashier could type; Backend rules,
/// reason length and the confirmation dialog are unchanged.
const _percentPresets = [5, 10, 15, 20];
const _amountPresets = [5000, 10000, 20000, 50000];
const _reasonPresets = [
  'Khách thân thiết',
  'Món lỗi / phục vụ chậm',
  'Khuyến mãi tại quầy',
];
const _otherReason = 'Khác';

class SessionDiscountForm extends StatefulWidget {
  const SessionDiscountForm({
    required this.view,
    required this.onSubmit,
    this.enabled = true,
    this.onChanged,
    super.key,
  });
  final SessionDiscount view;
  final bool enabled;
  final VoidCallback? onChanged;
  final Future<void> Function(String mode, num value, String reason) onSubmit;

  @override
  State<SessionDiscountForm> createState() => _SessionDiscountFormState();
}

class _SessionDiscountFormState extends State<SessionDiscountForm> {
  final _form = GlobalKey<FormState>();
  final _reasonKey = GlobalKey<FormFieldState<String>>();
  final _amountKey = GlobalKey<FormFieldState<String>>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  final _reasonFocus = FocusNode();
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
    // Rebuild so the selected quick-pick chip follows typed text too.
    _amount.addListener(_refresh);
    _reason.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    _reasonFocus.dispose();
    super.dispose();
  }

  void _pickAmount(String text) {
    _amount.text = text;
    // Clear a stale validation message once the field holds a picked value.
    if (_amountKey.currentState?.hasError == true) {
      _amountKey.currentState!.validate();
    }
  }

  void _pickReason(String label) {
    if (label == _otherReason) {
      _reason.clear();
      _reasonFocus.requestFocus();
      return;
    }
    _reason.text = label;
    if (_reasonKey.currentState?.hasError == true) {
      _reasonKey.currentState!.validate();
    }
  }

  Widget _chips({
    required List<(String label, bool selected, VoidCallback onTap)> items,
  }) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final item in items)
        ChoiceChip(
          label: Text(item.$1),
          selected: item.$2,
          onSelected: widget.enabled ? (_) => item.$3() : null,
        ),
    ],
  );

  num? _value(String text) => num.tryParse(text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    onChanged: widget.onChanged,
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
                  widget.onChanged?.call();
                }),
        ),
        const SizedBox(height: 12),
        const Text('Chọn nhanh mức giảm'),
        const SizedBox(height: 4),
        _chips(
          items: _mode == 'PERCENT'
              ? [
                  for (final percent in _percentPresets)
                    (
                      '$percent%',
                      _amount.text.trim() == '$percent',
                      () => _pickAmount('$percent'),
                    ),
                ]
              : [
                  for (final amount in _amountPresets)
                    if (amount < widget.view.subtotal)
                      (
                        formatVnd(amount),
                        _amount.text.trim() == '$amount',
                        () => _pickAmount('$amount'),
                      ),
                ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: _amountKey,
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
        const Text('Chọn nhanh lý do'),
        const SizedBox(height: 4),
        _chips(
          items: [
            for (final reason in _reasonPresets)
              (
                reason,
                _reason.text.trim() == reason,
                () => _pickReason(reason),
              ),
            (
              _otherReason,
              _reason.text.trim().isNotEmpty &&
                  !_reasonPresets.contains(_reason.text.trim()),
              () => _pickReason(_otherReason),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: _reasonKey,
          focusNode: _reasonFocus,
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
        // Same command as typing 0: only the reason is validated, and the
        // screen still asks for confirmation before Backend removes it.
        if (widget.view.discount > 0) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: !widget.enabled
                ? null
                : () async {
                    if (_reasonKey.currentState!.validate()) {
                      await widget.onSubmit(_mode, 0, _reason.text.trim());
                    }
                  },
            icon: const Icon(Icons.remove_circle_outline),
            label: const Text('Gỡ giảm giá'),
          ),
        ],
      ],
    ),
  );
}
