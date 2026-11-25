import 'package:flutter/material.dart';

/// Responsive card grid: the column count follows the real width (not a fixed ratio) and cards in a row share a
/// height, so wrapped text or large fonts grow the row instead of overflowing.
class CustomerGrid extends StatelessWidget {
  const CustomerGrid({
    required this.children,
    this.minTileWidth = 156,
    this.spacing = 12,
    super.key,
  });
  final List<Widget> children;
  final double minTileWidth, spacing;

  /// Column count for [width]; large text steps down one column so cards keep readable lines.
  static int columnsFor(
    double width,
    double scale,
    double minTile,
    double gap,
  ) {
    var columns = ((width + gap) / (minTile + gap)).floor();
    if (scale > 1.5 && columns > 1) columns -= 1;
    return columns < 1 ? 1 : columns;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final columns = columnsFor(
        constraints.maxWidth,
        scale,
        minTileWidth,
        spacing,
      );
      final rows = <Widget>[];
      for (var start = 0; start < children.length; start += columns) {
        final cells = <Widget>[];
        for (var i = 0; i < columns; i++) {
          if (i > 0) cells.add(SizedBox(width: spacing));
          final index = start + i;
          cells.add(
            Expanded(
              child: index < children.length
                  ? children[index]
                  : const SizedBox.shrink(),
            ),
          );
        }
        if (rows.isNotEmpty) rows.add(SizedBox(height: spacing));
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: cells,
            ),
          ),
        );
      }
      return Column(children: rows);
    },
  );
}
