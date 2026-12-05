import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The card above a list page's table that holds its search and filters: [search] and [actions] (day, reload…) on one line, the [chips]
/// that narrow the list under them. The same frame on every list page.
class ToolbarCard extends StatelessWidget {
  const ToolbarCard({
    required this.search,
    required this.chips,
    this.actions = const [],
    super.key,
  });

  /// The search box; it takes the room the actions leave.
  final Widget search;
  final List<Widget> actions;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      border: Border.all(color: AppColors.outlineVariant),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: search,
                ),
              ),
            ),
            for (final action in actions) ...[
              const SizedBox(width: 10),
              action,
            ],
          ],
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    ),
  );
}
