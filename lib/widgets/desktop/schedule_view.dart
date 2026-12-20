import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';

import 'schedule_format.dart';
import 'schedule_register_tab.dart';
import 'schedule_side_panel.dart';
import 'schedule_swap_tab.dart';
import 'schedule_week_grid.dart';

/// Đăng ký ca: the signed-in employee's shifts of one week (the manager's schedule, from the Backend), the replacement shifts of the
/// branch, and what the employee can do about each, including signing up for a shift the manager then approves or rejects.
class ScheduleView extends StatelessWidget {
  const ScheduleView({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    if (s.loading && !s.loaded && s.error == null) {
      return const DesktopMessageView(
        icon: Icons.hourglass_empty,
        title: 'Đang tải lịch làm…',
        busy: true,
      );
    }
    if (s.error != null && !s.loaded) {
      return DesktopMessageView(
        icon: Icons.event_busy_outlined,
        title: 'Chưa tải được lịch làm',
        message: s.error,
        actionLabel: 'Thử lại',
        onAction: s.load,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < 1000;
        final body = switch (s.tab) {
          ScheduleTab.register => ScheduleRegisterTab(controller: s),
          ScheduleTab.mine => _MineTab(controller: s, compact: compact),
          ScheduleTab.swap => ScheduleSwapTab(controller: s),
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Toolbar(controller: s),
            if (s.notice != null)
              DesktopBanner(
                key: const Key('schedule-notice'),
                message: s.notice!,
                isError: s.noticeIsError,
                onClose: s.clearNotice,
              ),
            if (s.error != null)
              DesktopBanner(
                key: const Key('schedule-error'),
                message: s.error!,
                isError: true,
                actionLabel: 'Thử lại',
                onAction: s.load,
              ),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final thisWeek = s.weekStart == scheduleWeekStart(DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Wrap(
              children: [
                for (final tab in s.tabs)
                  _TabButton(
                    tab: tab,
                    selected: s.tab == tab,
                    badge: tab == ScheduleTab.mine ? s.toConfirm.length : 0,
                    onTap: () => s.setTab(tab),
                  ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.outlined(
                key: const Key('schedule-prev'),
                tooltip: 'Tuần trước',
                onPressed: s.loading ? null : s.previousWeek,
                icon: const Icon(Icons.chevron_left),
              ),
              // Takes what is left of the row, so a narrow window or big text wraps the dates instead of overflowing.
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Tuần ${s.weekNumber} · ${scheduleDm(s.weekStart)} – ${scheduleDm(s.weekEnd)}/${s.weekEnd.year}',
                    key: const Key('schedule-week'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
              IconButton.outlined(
                key: const Key('schedule-next'),
                tooltip: 'Tuần sau',
                onPressed: s.loading ? null : s.nextWeek,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (s.contract != null)
            Tooltip(
              message: s.contract!.hint,
              child: Container(
                key: const Key('schedule-contract'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${s.contract!.label} · ${s.contract!.hint}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSecondaryContainer,
                  ),
                ),
              ),
            ),
          if (!thisWeek)
            TextButton(
              key: const Key('schedule-today'),
              onPressed: s.loading ? null : s.thisWeek,
              child: const Text('Về tuần này'),
            ),
          if (s.loading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.badge,
    required this.onTap,
  });
  final ScheduleTab tab;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? AppColors.onSurface : Colors.transparent,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      key: Key('schedule-tab-${tab.name}'),
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tab.label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: selected ? Colors.white : AppColors.onSurface,
              ),
            ),
            if (badge > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _MineTab extends StatelessWidget {
  const _MineTab({required this.controller, required this.compact});
  final DesktopScheduleController controller;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final panels = [
      ScheduleSelectionPanel(controller: controller),
      ScheduleAttentionPanel(controller: controller),
    ];
    return ListView(
      children: [
        ScheduleFigures(controller: controller),
        const SizedBox(height: 12),
        ScheduleWeekGrid(controller: controller),
        const SizedBox(height: 12),
        if (compact)
          for (final panel in panels) ...[panel, const SizedBox(height: 12)]
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 3, child: panels[0]),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: panels[1]),
              ],
            ),
          ),
      ],
    );
  }
}
