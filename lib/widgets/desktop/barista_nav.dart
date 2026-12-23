import 'package:flutter/material.dart';

import '../../desktop/desktop_workbench.dart';
import 'sidebar_nav_item.dart';

/// The Barista sections as sidebar items (wide and medium windows), the way the Cashier's are. The items keep the keys the chips have, so a
/// narrow window, which shows the same sections as chips above the content, and a wide one behave the same way.
class BaristaSectionNav extends StatelessWidget {
  const BaristaSectionNav({required this.workbench, super.key});
  final DesktopWorkbench workbench;

  static IconData _icon(BaristaSection section) => switch (section) {
    BaristaSection.tickets => Icons.local_cafe_outlined,
    BaristaSection.history => Icons.history,
    BaristaSection.notifications => Icons.notifications_outlined,
    BaristaSection.schedule => Icons.event_available_outlined,
    BaristaSection.payslips => Icons.payments_outlined,
    BaristaSection.settings => Icons.settings_outlined,
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: workbench.baristaChanges,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in BaristaSection.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: SidebarNavItem(
              key: Key('barista-section-${section.name}'),
              icon: _icon(section),
              label: section.label,
              badge: workbench.baristaBadge(section),
              selected: workbench.baristaSection.value == section,
              onTap: () => workbench.showBaristaSection(section),
            ),
          ),
      ],
    ),
  );
}
