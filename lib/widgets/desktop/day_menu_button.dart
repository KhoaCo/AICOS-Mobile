import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// "Ngày: Hôm nay ▾": one button that names the day a list shows and opens the other choices (a day, a week, every day, or a day picked
/// in the calendar). It takes one line, so a short window keeps its room for the list. [highlight] tells that the list is narrowed.
class DayMenuButton<T extends Enum> extends StatelessWidget {
  const DayMenuButton({
    required this.values,
    required this.selected,
    required this.buttonLabel,
    required this.itemLabel,
    required this.onSelected,
    this.highlight = true,
    this.tooltip = 'Chọn ngày xem phiếu',
    super.key,
  });

  final List<T> values;
  final T selected;

  /// What the button says for the chosen day, without the "Ngày:" in front.
  final String buttonLabel;

  /// The text of the menu entry for [value] (its name, and how many it holds).
  final String Function(T value) itemLabel;
  final ValueChanged<T> onSelected;
  final bool highlight;
  final String tooltip;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    tooltip: tooltip,
    onSelected: onSelected,
    itemBuilder: (_) => [
      for (final v in values)
        PopupMenuItem(
          key: Key('day-menu-${v.name}'),
          value: v,
          child: Text(
            itemLabel(v),
            style: TextStyle(
              fontWeight: selected == v ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        ),
    ],
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.secondaryContainer
            : AppColors.surfaceContainerLowest,
        border: Border.all(color: AppColors.primary),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Text(
            'Ngày: $buttonLabel',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    ),
  );
}
