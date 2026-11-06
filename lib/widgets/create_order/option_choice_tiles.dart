import 'package:flutter/material.dart';
import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import 'customization_options.dart';

class OptionChoiceTiles extends StatelessWidget {
  const OptionChoiceTiles({
    required this.options,
    required this.selectedIds,
    required this.enabledFor,
    required this.onSelected,
    super.key,
  });
  final List<Topping> options;
  final Set<String> selectedIds;
  final bool Function(Topping) enabledFor;
  final ValueChanged<Topping> onSelected;
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final option in options)
          ChoiceChip(
            label: Text(
              option.price == 0
                  ? option.name
                  : '${option.name} (+${formatOrderMoney(option.price)})',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            selected: selectedIds.contains(option.id),
            onSelected: enabledFor(option) ? (_) => onSelected(option) : null,
            selectedColor: AppColors.primary.withValues(alpha: .10),
            backgroundColor: Colors.white,
            checkmarkColor: AppColors.primary,
            side: BorderSide(
              color: selectedIds.contains(option.id)
                  ? AppColors.primary
                  : AppColors.outlineVariant,
            ),
            labelStyle: const TextStyle(color: AppColors.primary, fontSize: 11),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
      ],
    ),
  );
}
