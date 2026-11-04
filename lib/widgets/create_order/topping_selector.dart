import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import 'customization_options.dart';

class ProductToppingSelector extends StatelessWidget {
  const ProductToppingSelector({
    required this.searchController,
    required this.query,
    required this.recommended,
    required this.others,
    required this.quantities,
    required this.onSearch,
    required this.onClearSearch,
    required this.onChanged,
    this.enabledFor,
    super.key,
  });
  final TextEditingController searchController;
  final String query;
  final List<Topping> recommended;
  final List<Topping> others;
  final Map<String, int> quantities;
  final ValueChanged<String> onSearch;
  final VoidCallback onClearSearch;
  final void Function(Topping topping, int quantity) onChanged;
  final bool Function(Topping)? enabledFor;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextField(
        controller: searchController,
        onChanged: onSearch,
        decoration: InputDecoration(
          hintText: 'Tìm nhanh topping: Thạch, Trân châu, Macchiato...',
          prefixIcon: const Icon(Icons.search, size: 17),
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Xóa tìm kiếm topping',
                  onPressed: onClearSearch,
                  icon: const Icon(Icons.close, size: 16),
                ),
          isDense: true,
        ),
      ),
      const SizedBox(height: 10),
      if (recommended.isEmpty && others.isEmpty)
        const _EmptyToppings()
      else ...[
        if (recommended.isNotEmpty) ...[
          const _GroupLabel(
            icon: Icons.recommend_outlined,
            label: 'GỢI Ý PHÙ HỢP NHẤT VỚI MÓN NÀY',
            color: AppColors.secondary,
          ),
          const SizedBox(height: 6),
          for (final topping in recommended) ...[
            _ToppingRow(
              key: ValueKey('topping:${topping.id}'),
              topping: topping,
              enabled: enabledFor?.call(topping) ?? true,
              recommended: true,
              quantity: quantities[topping.id] ?? 0,
              onChanged: (quantity) => onChanged(topping, quantity),
            ),
            const SizedBox(height: 6),
          ],
        ],
        if (others.isNotEmpty) ...[
          const SizedBox(height: 3),
          const _GroupLabel(
            icon: Icons.tune,
            label: 'CÁC TOPPING KHÁC',
            color: AppColors.onSurfaceVariant,
          ),
          const SizedBox(height: 6),
          for (final topping in others) ...[
            _ToppingRow(
              key: ValueKey('topping:${topping.id}'),
              topping: topping,
              enabled: enabledFor?.call(topping) ?? true,
              recommended: false,
              quantity: quantities[topping.id] ?? 0,
              onChanged: (quantity) => onChanged(topping, quantity),
            ),
            const SizedBox(height: 6),
          ],
        ],
      ],
    ],
  );
}

class _ToppingRow extends StatelessWidget {
  const _ToppingRow({
    required this.topping,
    required this.recommended,
    required this.quantity,
    required this.onChanged,
    required this.enabled,
    super.key,
  });
  final Topping topping;
  final bool recommended;
  final int quantity;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: quantity > 0
          ? AppColors.primary.withValues(alpha: .05)
          : Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: quantity > 0
            ? AppColors.primary.withValues(alpha: .4)
            : AppColors.surfaceContainerHighest,
      ),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 28,
          child: Checkbox(
            value: quantity > 0,
            onChanged: enabled
                ? (selected) => onChanged(selected == true ? 1 : 0)
                : null,
            visualDensity: VisualDensity.compact,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 5,
                runSpacing: 3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    topping.name,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (recommended) const _RecommendedBadge(),
                ],
              ),
              Text(
                '+${formatOrderMoney(topping.price)}',
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        if (quantity == 0)
          OutlinedButton(
            onPressed: enabled ? () => onChanged(1) : null,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('+ Chọn', style: TextStyle(fontSize: 9)),
          )
        else
          _ToppingQuantity(
            value: quantity,
            onDecrease: () => onChanged(quantity - 1),
            onIncrease: quantity < topping.maxQuantity
                ? () => onChanged(quantity + 1)
                : null,
          ),
      ],
    ),
  );
}

class _ToppingQuantity extends StatelessWidget {
  const _ToppingQuantity({
    required this.value,
    required this.onDecrease,
    required this.onIncrease,
  });
  final int value;
  final VoidCallback onDecrease;
  final VoidCallback? onIncrease;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainer,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: AppColors.surfaceContainerHighest),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SmallButton(icon: Icons.remove, onPressed: onDecrease),
        SizedBox(
          width: 24,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primary,
              fontFamily: 'SpaceGrotesk',
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _SmallButton(icon: Icons.add, onPressed: onIncrease),
      ],
    ),
  );
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.icon, required this.onPressed});
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 27,
    height: 27,
    child: IconButton(
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 14),
    ),
  );
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({
    required this.icon,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 5),
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: .35,
          ),
        ),
      ),
    ],
  );
}

class _RecommendedBadge extends StatelessWidget {
  const _RecommendedBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.secondaryContainer,
      borderRadius: BorderRadius.circular(6),
    ),
    child: const Text(
      'Khuyên dùng',
      style: TextStyle(
        color: AppColors.secondary,
        fontSize: 8,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _EmptyToppings extends StatelessWidget {
  const _EmptyToppings();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 18),
    child: Column(
      children: [
        Icon(Icons.search_off, color: AppColors.outline, size: 28),
        SizedBox(height: 5),
        Text(
          'Không tìm thấy topping phù hợp',
          style: TextStyle(color: AppColors.outline, fontSize: 11),
        ),
      ],
    ),
  );
}

String normalizeVietnamese(String value) {
  var normalized = value.toLowerCase();
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  for (final entry in groups.entries) {
    for (final character in entry.value.split('')) {
      normalized = normalized.replaceAll(character, entry.key);
    }
  }
  return normalized;
}
