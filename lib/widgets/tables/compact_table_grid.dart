import 'package:flutter/material.dart';

/// Dense table layout; grows cards rather than clipping enlarged text.
class CompactTableGrid extends StatelessWidget {
  const CompactTableGrid({
    required this.itemCount,
    required this.itemBuilder,
    this.hasOperationalBadges = false,
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final bool hasOperationalBadges;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final minimumWidth = textScale > 1.2 ? 144.0 : 100.0;
    final height =
        (hasOperationalBadges ? 148.0 : 128.0) +
        (textScale - 1).clamp(0, double.maxFinite) * 70;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 0) return const SizedBox.shrink();
        final columns = ((constraints.maxWidth + 8) / (minimumWidth + 8))
            .floor()
            .clamp(1, 5);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: height,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}
