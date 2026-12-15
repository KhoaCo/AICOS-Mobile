import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../models/work_schedule.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'schedule_format.dart';

/// The week of the signed-in employee: a row per shift template of the branch, a column per day, a cell per shift the manager gave.
class ScheduleWeekGrid extends StatelessWidget {
  const ScheduleWeekGrid({required this.controller, super.key});
  final DesktopScheduleController controller;

  static const _labelWidth = 130.0;
  static const _minCell = 92.0;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final days = [
      for (var i = 0; i < 7; i++) s.weekStart.add(Duration(days: i)),
    ];
    final templateIds = {for (final t in s.templates) t.id};
    final other = [
      for (final a in s.assignments)
        if (a.workShiftId == null || !templateIds.contains(a.workShiftId)) a,
    ];
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, box) {
            final needed = _labelWidth + 7 * _minCell;
            final width = box.maxWidth < needed ? needed : box.maxWidth;
            final cell = (width - _labelWidth) / 7;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: _labelWidth,
                          child: Text(
                            'Ca làm việc',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        for (var i = 0; i < 7; i++)
                          SizedBox(
                            width: cell,
                            child: _DayHeader(
                              label: scheduleWeekdays[i],
                              day: days[i],
                              today: days[i] == s.today,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (s.templates.isEmpty && other.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Chi nhánh chưa có ca làm mẫu nào.',
                          key: Key('schedule-no-templates'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    for (final t in s.templates)
                      _GridRow(
                        controller: s,
                        label: t.name,
                        sub: '${t.range} · ${scheduleHoursText(t.hours)} giờ',
                        days: days,
                        cell: cell,
                        pick: (a) => a.workShiftId == t.id,
                      ),
                    if (other.isNotEmpty)
                      _GridRow(
                        controller: s,
                        label: 'Ca khác',
                        sub: 'Ca thay thế, ca ngoài mẫu',
                        days: days,
                        cell: cell,
                        pick: (a) => other.contains(a),
                      ),
                    const SizedBox(height: 10),
                    const _Legend(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.label,
    required this.day,
    required this.today,
  });
  final String label;
  final DateTime day;
  final bool today;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 2),
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: BoxDecoration(
      color: today ? AppColors.secondaryFixed : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ${scheduleDm(day)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: today ? FontWeight.w900 : FontWeight.w700,
            fontSize: 12,
          ),
        ),
        if (today)
          const Text(
            'Hôm nay',
            key: Key('schedule-today-label'),
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
          ),
      ],
    ),
  );
}

class _GridRow extends StatelessWidget {
  const _GridRow({
    required this.controller,
    required this.label,
    required this.sub,
    required this.days,
    required this.cell,
    required this.pick,
  });
  final DesktopScheduleController controller;
  final String label, sub;
  final List<DateTime> days;
  final double cell;
  final bool Function(ShiftAssignment) pick;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: ScheduleWeekGrid._labelWidth,
          child: Padding(
            padding: const EdgeInsets.only(top: 8, right: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final day in days)
          SizedBox(
            width: cell,
            child: DecoratedBox(
              // Today's column is tinted all the way down, so the eye finds it at once.
              decoration: BoxDecoration(
                color: day == controller.today
                    ? AppColors.secondaryFixed.withValues(alpha: 0.35)
                    : null,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  for (final a in controller.on(day).where(pick))
                    _ShiftCell(
                      assignment: a,
                      selected: controller.selectedId == a.id,
                      onTap: () => controller.select(a.id),
                    ),
                  if (!controller.on(day).any(pick))
                    Container(
                      margin: const EdgeInsets.all(2),
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: const Text(
                        '—',
                        style: TextStyle(color: AppColors.outline),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

({Color fill, Color text}) _statusColors(String status) => switch (status) {
  'Confirmed' => (fill: AppColors.primaryContainer, text: Colors.white),
  'Assigned' => (
    fill: AppColors.secondaryFixed,
    text: AppColors.onSecondaryContainer,
  ),
  'Declined' ||
  'Rejected' => (fill: AppColors.errorContainer, text: AppColors.error),
  _ => (fill: AppColors.surfaceContainerHigh, text: AppColors.onSurfaceVariant),
};

class _ShiftCell extends StatelessWidget {
  const _ShiftCell({
    required this.assignment,
    required this.selected,
    required this.onTap,
  });
  final ShiftAssignment assignment;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    final colors = _statusColors(a.status);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: colors.fill,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: Key('schedule-cell-${a.id}'),
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? AppColors.onSurface : Colors.transparent,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  a.statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: colors.text,
                  ),
                ),
                Text(
                  a.range,
                  maxLines: 1,
                  style: TextStyle(fontSize: 11, color: colors.text),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 14,
    runSpacing: 4,
    children: [
      for (final entry in const [
        ('Confirmed', 'Đã xác nhận'),
        ('Assigned', 'Chờ xác nhận'),
        ('Requested', 'Chờ quản lý duyệt'),
        ('Declined', 'Đã từ chối'),
        ('Replaced', 'Đã có người thay'),
      ])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: _statusColors(entry.$1).fill,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: AppColors.outlineVariant),
              ),
            ),
            const SizedBox(width: 5),
            Text(entry.$2, style: const TextStyle(fontSize: 11)),
          ],
        ),
    ],
  );
}
