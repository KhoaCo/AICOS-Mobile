import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';

/// One figure of a page: a tinted icon, what it is, the value, and small lines under it. The same card heads Báo cáo, Sơ đồ bàn and
/// Ca thu ngân. [extra] goes under the lines (the change against the last period); [compact] is the same card with a smaller icon and
/// type, for a row that shares its line with a title and controls.
class KpiCard extends StatelessWidget {
  const KpiCard({
    required this.valueKey,
    required this.label,
    required this.value,
    required this.icon,
    this.lines = const [],
    this.lineKeys = const {},
    this.extra,
    this.compact = false,
    super.key,
  });
  final String valueKey, label, value;
  final IconData icon;

  /// Small grey lines under the value.
  final List<String> lines;

  /// Keys for some of [lines], by the position of the line.
  final Map<int, Key> lineKeys;

  /// Anything that does not fit a grey line, under the lines.
  final Widget? extra;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final box = compact ? 36.0 : 52.0;
    return DesktopPanel(
      child: Padding(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
            : const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: box,
              height: box,
              decoration: BoxDecoration(
                color: AppColors.primaryFixed.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(compact ? 10 : 14),
              ),
              child: Icon(
                icon,
                color: AppColors.primary,
                size: compact ? 20 : 28,
              ),
            ),
            SizedBox(width: compact ? 10 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: compact ? 12 : 14),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      key: Key(valueKey),
                      style: TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: compact ? 22 : 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  for (var i = 0; i < lines.length; i++)
                    Text(
                      lines[i],
                      key: lineKeys[i],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 11 : 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ?extra,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cards in a row when they fit ([rowFrom] wide or more, 900 by default), two by two from [pairFrom] (520), one under another below
/// that. The cards of a row are as tall as the tallest of them, and a last row with fewer cards keeps their width.
class KpiWrap extends StatelessWidget {
  const KpiWrap({
    required this.cards,
    this.rowFrom = 900,
    this.pairFrom = 520,
    super.key,
  });
  final List<Widget> cards;
  final double rowFrom, pairFrom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= rowFrom
          ? cards.length
          : box.maxWidth >= pairFrom
          ? 2
          : 1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var start = 0; start < cards.length; start += columns) ...[
            if (start > 0) const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(
                      child: start + i < cards.length
                          ? cards[start + i]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}
