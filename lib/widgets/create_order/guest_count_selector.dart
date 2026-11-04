import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class GuestCountSelector extends StatelessWidget {
  const GuestCountSelector({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int value;
  final ValueChanged<int> onChanged;

  Future<void> _edit(BuildContext context) async {
    final count = await showDialog<int>(
      context: context,
      builder: (_) => _GuestCountDialog(initialValue: value),
    );
    if (count != null && context.mounted) onChanged(count);
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton.filledTonal(
        tooltip: 'Giảm số khách',
        onPressed: value > 1 ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove, size: 16),
      ),
      SizedBox(
        width: 48,
        child: TextButton(
          onPressed: () => _edit(context),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: Tooltip(
            message: 'Nhập số khách',
            child: Text(
              '$value',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
      IconButton.filled(
        tooltip: 'Tăng số khách',
        onPressed: () => onChanged(value + 1),
        icon: const Icon(Icons.add, size: 16),
      ),
    ],
  );
}

class _GuestCountDialog extends StatefulWidget {
  const _GuestCountDialog({required this.initialValue});
  final int initialValue;

  @override
  State<_GuestCountDialog> createState() => _GuestCountDialogState();
}

class _GuestCountDialogState extends State<_GuestCountDialog> {
  final _form = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: '${widget.initialValue}',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, int.parse(_controller.text));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nhập số khách'),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Số khách',
            helperText: 'Số ghế của bàn chỉ là tham khảo.',
            helperMaxLines: 2,
          ),
          validator: (text) {
            final count = int.tryParse(text ?? '');
            return count == null || count < 1
                ? 'Nhập số khách là số nguyên lớn hơn 0.'
                : null;
          },
          onFieldSubmitted: (_) => _save(),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(onPressed: _save, child: const Text('Xác nhận')),
    ],
  );
}
