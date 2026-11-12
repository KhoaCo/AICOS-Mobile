import 'package:flutter/material.dart';

import '../../models/main_cup_serving.dart';

enum MainCupFilter {
  all('Tất cả'),
  ready('Sẵn sàng nhận'),
  mine('Ly của tôi'),
  preparing('Đang chờ / pha'),
  served('Đã giao');

  const MainCupFilter(this.label);
  final String label;

  bool matches(MainCup cup, String? userId) => switch (this) {
    all => true,
    ready => cup.service == 'Available',
    mine =>
      userId != null &&
          cup.owner == userId &&
          {'Reserved', 'Carrying', 'Review'}.contains(cup.service),
    preparing => cup.service == 'Waiting',
    served => cup.service == 'Served',
  };
}

class MainCupFilters extends StatelessWidget {
  const MainCupFilters({
    required this.snapshot,
    required this.userId,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final MainCupSnapshot snapshot;
  final String? userId;
  final MainCupFilter selected;
  final ValueChanged<MainCupFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final served = snapshot.cups.where((cup) => cup.service == 'Served').length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Đã giao $served/${snapshot.cups.length} ly'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final filter in MainCupFilter.values)
              ChoiceChip(
                label: Text(
                  '${filter.label} (${snapshot.cups.where((cup) => filter.matches(cup, userId)).length})',
                ),
                selected: selected == filter,
                onSelected: (_) => onSelected(filter),
              ),
          ],
        ),
      ],
    );
  }
}
