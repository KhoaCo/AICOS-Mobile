import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';

/// One titled block of the Settings screen: a heading and its rows.
class SettingsCard extends StatelessWidget {
  const SettingsCard({
    required this.title,
    required this.icon,
    required this.children,
    super.key,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DesktopPanel(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    ),
  );
}

/// A label and its value. The value wraps (never cut), so a long host name or a big text size still reads in full.
class SettingsRow extends StatelessWidget {
  const SettingsRow(this.label, this.value, {this.valueKey, super.key});
  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 128,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            key: valueKey,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// A sentence under a card's rows that explains what the state means.
class SettingsNote extends StatelessWidget {
  const SettingsNote(this.text, {this.valueKey, super.key});
  final String text;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      key: valueKey,
      style: const TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
    ),
  );
}
