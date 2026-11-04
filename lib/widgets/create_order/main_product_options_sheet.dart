import 'package:flutter/material.dart';

import '../../controllers/main_option_selection.dart';
import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import 'customization_header.dart';
import 'customization_footer.dart';
import 'main_option_group_section.dart';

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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                children: [
                  for (final group in widget.product.optionGroups) ...[
                    MainOptionGroupSection(
                      key: ValueKey(group.id),
                      group: group,
                      selectedIds: Set.unmodifiable(_selection.selected),
                      onToggle: (id) =>
                          setState(() => _selection.toggle(group, id)),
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
                  const Text(
                    'Ghi chú cho Bar pha chế',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _note,
                    maxLength: 300,
                    maxLines: 2,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      hintText: 'Ví dụ: Kem để riêng, làm nóng, ít sữa...',
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            ProductCustomizationFooter(
              enabled: _selection.error == null,
              quantity: _quantity,
              total: _item.totalPrice,
              editing: widget.initial != null,
              onDecrease: _quantity > 1
                  ? () => setState(() => _quantity--)
                  : null,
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
