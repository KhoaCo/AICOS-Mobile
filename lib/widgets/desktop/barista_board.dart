import 'package:flutter/material.dart';

import '../../desktop/desktop_kds_controller.dart';
import '../../desktop/desktop_schedule_controller.dart';
import '../../desktop/desktop_workbench.dart';
import '../../desktop/realtime/realtime_coordinator.dart';
import '../../theme/app_theme.dart';
import 'kds_board.dart';
import 'schedule_view.dart';

/// The Barista workspace: the tickets to make and, beside them, the employee's own schedule and shift sign-ups, the same pages the
/// Cashier has. Without a schedule (Demo has no workforce) it is just the tickets.
class BaristaBoard extends StatelessWidget {
  const BaristaBoard({
    required this.kds,
    required this.section,
    required this.onSelect,
    this.schedule,
    this.sectionsInSidebar = false,
    this.realtime,
    super.key,
  });

  final DesktopKdsController kds;
  final DesktopScheduleController? schedule;

  /// Which part is on screen; it lives in the workbench so a resize does not reset it.
  final ValueNotifier<BaristaSection> section;
  final RealtimeCoordinator? realtime;

  /// Opens a part (the workbench also reads the schedule when it is opened).
  final ValueChanged<BaristaSection> onSelect;

  /// Wide and medium windows list the parts in the sidebar; a narrow one keeps them as chips above the content.
  final bool sectionsInSidebar;

  @override
  Widget build(BuildContext context) {
    final s = schedule;
    if (s == null) return KdsBoard(controller: kds, realtime: realtime);
    return ValueListenableBuilder<BaristaSection>(
      valueListenable: section,
      builder: (context, current, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!sectionsInSidebar)
            ListenableBuilder(
              listenable: s,
              builder: (context, _) => _SectionBar(
                current: current,
                toConfirm: s.toConfirm.length,
                onSelect: onSelect,
              ),
            ),
          Expanded(
            child: current == BaristaSection.tickets
                ? KdsBoard(controller: kds, realtime: realtime)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: ListenableBuilder(
                      listenable: s,
                      builder: (context, _) => ScheduleView(controller: s),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SectionBar extends StatelessWidget {
  const _SectionBar({
    required this.current,
    required this.toConfirm,
    required this.onSelect,
  });
  final BaristaSection current;

  /// Shifts waiting for the employee's confirmation, shown as a number on the schedule button.
  final int toConfirm;
  final ValueChanged<BaristaSection> onSelect;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in BaristaSection.values)
            ChoiceChip(
              key: Key('barista-section-${item.name}'),
              selected: current == item,
              onSelected: (_) => onSelect(item),
              label: Text(
                item == BaristaSection.schedule && toConfirm > 0
                    ? '${item.label} ($toConfirm)'
                    : item.label,
              ),
              labelStyle: TextStyle(
                fontWeight: FontWeight.w800,
                color: current == item ? Colors.white : AppColors.onSurface,
              ),
              selectedColor: AppColors.primaryContainer,
              checkmarkColor: Colors.white,
            ),
        ],
      ),
    ),
  );
}
