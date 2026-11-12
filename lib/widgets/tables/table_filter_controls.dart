import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class TableFilterRow extends StatelessWidget {
  const TableFilterRow({required this.children, this.leading, super.key});

  final List<Widget> children;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ?leading,
            for (var index = 0; index < children.length; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              children[index],
            ],
          ],
        ),
      ),
    );
  }
}

class TableFilterChip extends StatelessWidget {
  const TableFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.strong = false,
    this.dotColor,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final bool strong;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final selectedBackground = strong
        ? AppColors.primary
        : AppColors.primaryFixed;
    final selectedForeground = strong ? Colors.white : AppColors.primary;
    return Material(
      color: selected
          ? selectedBackground
          : strong
          ? AppColors.surfaceContainer
          : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(strong ? 8 : 999),
        side: strong
            ? BorderSide.none
            : BorderSide(
                color: selected
                    ? const Color(0xFFEABDA0)
                    : AppColors.surfaceContainerHighest,
              ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(strong ? 8 : 999),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: strong ? 12 : 10,
            vertical: strong ? 7 : 5,
          ),
          child: Row(
            children: [
              if (dotColor != null) ...[
                CircleAvatar(radius: 3.5, backgroundColor: dotColor),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? selectedForeground
                      : AppColors.onSurfaceVariant,
                  fontSize: strong ? 12 : 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
