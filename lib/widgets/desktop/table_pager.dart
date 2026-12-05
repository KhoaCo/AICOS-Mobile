import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Under a table: previous · the page numbers around the current one · next. The keys are `<keyPrefix>-prev`, `-next` and `-page-N`.
class TablePager extends StatelessWidget {
  const TablePager({
    required this.keyPrefix,
    required this.current,
    required this.pageCount,
    required this.onPage,
    super.key,
  });
  final String keyPrefix;
  final int current, pageCount;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final from = (current - 2).clamp(0, (pageCount - 5).clamp(0, pageCount));
    final to = (from + 5).clamp(0, pageCount);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: Key('$keyPrefix-prev'),
          tooltip: 'Trang trước',
          onPressed: current > 0 ? () => onPage(current - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        for (var i = from; i < to; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Material(
              color: i == current
                  ? AppColors.surfaceContainerHigh
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                key: Key('$keyPrefix-page-${i + 1}'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => onPage(i),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontWeight: i == current
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          key: Key('$keyPrefix-next'),
          tooltip: 'Trang sau',
          onPressed: current < pageCount - 1 ? () => onPage(current + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}
