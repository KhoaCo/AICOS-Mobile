import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The header of a page that has its own title: the title and a line under it at the left, the shift, refresh and notification controls
/// ([trailing]) at the right. [tight] (a short window) keeps the title only.
class DesktopPageHeader extends StatelessWidget {
  const DesktopPageHeader({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.tight = false,
    super.key,
  });
  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool tight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                key: const Key('page-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (!tight)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    ),
  );
}
