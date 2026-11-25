import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'customer_state_views.dart';

/// Title row used at the top of Guest/Customer tabs. Wraps under large text instead of clipping.
class CustomerTabHeader extends StatelessWidget {
  const CustomerTabHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    this.showDemo = false,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showDemo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (showDemo) const DemoBadge(),
              ],
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
          ],
        ),
        ?trailing,
      ],
    ),
  );
}
