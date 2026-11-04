import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';

class ProductSizeSelector extends StatelessWidget {
  const ProductSizeSelector({
    required this.product,
    required this.selected,
    required this.onSelected,
    super.key,
  });
  final Product product;
  final ProductSize selected;
  final ValueChanged<ProductSize> onSelected;

  @override
  Widget build(BuildContext context) => CustomizationSizeSelector(
    sizes: product.sizes,
    selected: selected,
    onSelected: onSelected,
  );
}

class CustomizationSizeSelector extends StatelessWidget {
  const CustomizationSizeSelector({
    required this.sizes,
    required this.selected,
    required this.onSelected,
    this.isRequired = true,
    this.enabledFor,
    super.key,
  });

  final List<ProductSize> sizes;
  final ProductSize? selected;
  final ValueChanged<ProductSize> onSelected;
  final bool isRequired;
  final bool Function(ProductSize)? enabledFor;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Chọn Kích Cỡ (Size)',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            isRequired ? '*Bắt buộc chọn 1' : 'Tùy chọn tối đa 1',
            style: const TextStyle(color: AppColors.secondary, fontSize: 9),
          ),
        ],
      ),
      const SizedBox(height: 8),
      LayoutBuilder(
        builder: (context, constraints) {
          if (sizes.isEmpty || constraints.maxWidth <= 0) {
            return const SizedBox.shrink();
          }
          final columns = ((constraints.maxWidth + 8) / 100).floor().clamp(
            1,
            sizes.length,
          );
          final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final size in sizes)
                SizedBox(
                  width: width,
                  child: _SizeOption(
                    size: size,
                    selected: selected?.id != null
                        ? selected!.id == size.id
                        : selected?.name == size.name,
                    onTap: enabledFor?.call(size) == false
                        ? null
                        : () => onSelected(size),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class CustomizationOptionAccordion extends StatelessWidget {
  const CustomizationOptionAccordion({
    required this.icon,
    required this.title,
    required this.description,
    required this.badge,
    required this.expanded,
    required this.onToggle,
    required this.child,
    this.badgeActive = false,
    super.key,
  });
  final IconData icon;
  final String title;
  final String description;
  final String badge;
  final bool expanded;
  final bool badgeActive;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.surfaceContainerHighest),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        InkWell(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(icon, size: 18, color: AppColors.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        description,
                        style: const TextStyle(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 9,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: _SelectionBadge(text: badge, active: badgeActive),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: expanded ? .5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: const Icon(
                    Icons.expand_more,
                    size: 20,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerLow,
              border: Border(
                top: BorderSide(color: AppColors.surfaceContainer),
              ),
            ),
            child: child,
          ),
          crossFadeState: expanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 180),
        ),
      ],
    ),
  );
}

class CustomizationSelectionRow extends StatelessWidget {
  const CustomizationSelectionRow({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Material(
      color: selected ? AppColors.primary.withValues(alpha: .08) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? AppColors.primary
              : AppColors.surfaceContainerHighest,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? AppColors.primary : AppColors.onSurface,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle,
                  size: 18,
                  color: AppColors.primary,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SizeOption extends StatelessWidget {
  const _SizeOption({
    required this.size,
    required this.selected,
    required this.onTap,
  });
  final ProductSize size;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? .5 : 1,
    child: Material(
      color: selected ? AppColors.primary.withValues(alpha: .08) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? AppColors.primary
              : AppColors.surfaceContainerHighest,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            children: [
              Text(
                'Size ${size.name}',
                style: TextStyle(
                  color: selected ? AppColors.primary : AppColors.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '+${formatOrderMoney(size.extraPrice)}',
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SelectionBadge extends StatelessWidget {
  const _SelectionBadge({required this.text, required this.active});
  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: active
          ? AppColors.secondaryContainer
          : AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: active
            ? AppColors.secondary.withValues(alpha: .3)
            : AppColors.surfaceContainerHighest,
      ),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: active ? AppColors.secondary : AppColors.primary,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

String formatOrderMoney(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
