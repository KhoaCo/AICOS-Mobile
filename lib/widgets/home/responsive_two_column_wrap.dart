import 'package:flutter/material.dart';

class ResponsiveTwoColumnWrap extends StatelessWidget {
  const ResponsiveTwoColumnWrap({
    required this.children,
    this.spacing = 10,
    this.twoColumnBreakpoint = 300,
    super.key,
  });

  final List<Widget> children;
  final double spacing;
  final double twoColumnBreakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (!availableWidth.isFinite || availableWidth <= 0) {
          return const SizedBox.shrink();
        }

        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final useTwoColumns =
            availableWidth >= twoColumnBreakpoint * textScale &&
            availableWidth > spacing;
        final itemWidth = useTwoColumns
            ? (availableWidth - spacing) / 2
            : availableWidth;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}
