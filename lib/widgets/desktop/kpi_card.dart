import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';

/// One figure of a page: a tinted icon, what it is, the value, and small lines under it.
class KpiCard extends StatelessWidget {
  const KpiCard({
    required this.valueKey,
    required this.label,
    required this.value,
    required this.icon,
    this.lines = const [],
    super.key,
  });
  final String valueKey, label, value;
  final IconData icon;

  /// Small grey lines under the value.
  final List<String> lines;

  @override
  Widget build(BuildContext context) => DesktopPanel(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primaryFixed.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.primary, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    key: Key(valueKey),
                    style: const TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                for (final line in lines)
                  Text(
                    line,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Cards in a row when they fit (900 wide or more), two by two from 520, one under another below that.
class KpiWrap extends StatelessWidget {
  const KpiWrap({required this.cards, super.key});
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 900
          ? cards.length
          : box.maxWidth >= 520
          ? 2
          : 1;
      final width = (box.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final card in cards) SizedBox(width: width, child: card),
        ],
      );
    },
  );
}
