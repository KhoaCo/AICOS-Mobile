import '../models/order_creation_models.dart';

/// Cardinality and dependency rules use option IDs, never translated labels.
class MainOptionSelection {
  MainOptionSelection(this.product, [Iterable<String>? initial])
    : selected = {
        ...?initial,
        if (initial == null)
          for (final group in product.optionGroups)
            for (final option in group.options)
              if (option.isDefault) option.id,
      };
  final Product product;
  final Set<String> selected;

  void toggle(ProductOptionGroup group, String optionId) {
    final option = group.options.where((o) => o.id == optionId).firstOrNull;
    if (option == null) return;
    if (!selected.contains(optionId) &&
        ((option.requiresOptionId != null &&
                !selected.contains(option.requiresOptionId)) ||
            (!group.singleChoice &&
                group.options.where((o) => selected.contains(o.id)).length >=
                    group.maxSelect))) {
      return;
    }
    if (selected.contains(optionId)) {
      if (group.singleChoice && group.minSelect > 0) return;
      selected.remove(optionId);
    } else {
      if (group.singleChoice) {
        selected.removeAll(group.options.map((o) => o.id));
      }
      selected.add(optionId);
    }
    var changed = true;
    while (changed) {
      final before = selected.length;
      for (final option in product.optionGroups.expand((g) => g.options)) {
        if (option.requiresOptionId != null &&
            !selected.contains(option.requiresOptionId)) {
          selected.remove(option.id);
        }
      }
      changed = before != selected.length;
    }
  }

  String? get error {
    final options = product.optionGroups.expand((g) => g.options).toList();
    if (selected.any((id) => !options.any((o) => o.id == id))) {
      return 'Có tùy chọn không còn trong thực đơn. Vui lòng chọn lại.';
    }
    for (final group in product.optionGroups) {
      final count = group.options.where((o) => selected.contains(o.id)).length;
      if (count < group.minSelect || count > group.maxSelect) {
        return '${group.name}: chọn ${group.minSelect}–${group.maxSelect} tùy chọn.';
      }
      for (final option in group.options.where(
        (o) => selected.contains(o.id),
      )) {
        if (option.requiresOptionId != null &&
            !selected.contains(option.requiresOptionId)) {
          return '${option.name} cần chọn thêm tùy chọn đi kèm.';
        }
      }
    }
    return null;
  }
}
