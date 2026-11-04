import 'package:flutter/material.dart';

import '../../controllers/main_option_selection.dart';
import '../../models/order_creation_models.dart';
import 'customization_header.dart';
import 'customization_footer.dart';
import 'customization_options.dart';

class MainProductOptionsSheet extends StatefulWidget {
  const MainProductOptionsSheet({
    required this.product,
    required this.onSave,
    this.initial,
    super.key,
  });
  final Product product;
  final CartItem? initial;
  final ValueChanged<CartItem> onSave;
  @override
  State<MainProductOptionsSheet> createState() => _MainProductOptionsState();
}

class _MainProductOptionsState extends State<MainProductOptionsSheet> {
  late final _selection = MainOptionSelection(
    widget.product,
    widget.initial?.backendOptionIds,
  );
  late final _note = TextEditingController(text: widget.initial?.note ?? '');
  late int _quantity = widget.initial?.quantity ?? 1;
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  CartItem get _item => CartItem(
    id: widget.initial?.id ?? '',
    product: widget.product,
    size: widget.product.sizes.first,
    quantity: _quantity,
    toppings: const [],
    note: _note.text,
    backendOptionIds: _selection.selected.toList(),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .88,
        child: Column(
          children: [
            ProductCustomizationHeader(product: widget.product),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final group in widget.product.optionGroups) ...[
                    Text(
                      '${group.name}${group.minSelect > 0 ? ' · Bắt buộc' : ' · Tùy chọn'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final option in group.options)
                          FilterChip(
                            label: Text(
                              '${option.name} (${formatOrderMoney(option.price)})',
                            ),
                            selected: _selection.selected.contains(option.id),
                            onSelected:
                                option.requiresOptionId != null &&
                                    !_selection.selected.contains(
                                      option.requiresOptionId,
                                    )
                                ? null
                                : (_) => setState(
                                    () => _selection.toggle(group, option.id),
                                  ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_selection.error case final error?)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  TextField(
                    controller: _note,
                    maxLength: 300,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Ghi chú món'),
                  ),
                ],
              ),
            ),
            ProductCustomizationFooter(
              enabled: _selection.error == null,
              quantity: _quantity,
              total: _item.totalPrice,
              editing: widget.initial != null,
              onDecrease: () =>
                  setState(() => _quantity = (_quantity - 1).clamp(1, 99)),
              onIncrease: () =>
                  setState(() => _quantity = (_quantity + 1).clamp(1, 99)),
              onSave: () {
                if (_selection.error != null || _note.text.length > 300) return;
                widget.onSave(_item);
              },
            ),
          ],
        ),
      ),
    ),
  );
}
