import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../models/work_schedule.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'schedule_format.dart';

/// Đăng ký ca: the employee signs up for the shift templates of the branch on the days of the week shown. Nothing is scheduled until the
/// Branch Manager approves it; until then the sign-up can be taken back. What each row says comes from the Backend's own answer.
class ScheduleRegisterTab extends StatelessWidget {
  const ScheduleRegisterTab({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final templates = s.templates;
    return ListView(
      children: [
        const _Hint(),
        const SizedBox(height: 12),
        if (templates.isEmpty)
          const DesktopPanel(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Chi nhánh chưa có ca làm nào để đăng ký. Nhờ quản lý tạo ca.',
                key: Key('schedule-signup-no-templates'),
              ),
            ),
          )
        else
          for (var i = 0; i < 7; i++) ...[
            _DayCard(
              controller: s,
              day: s.weekStart.add(Duration(days: i)),
              templates: templates,
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: AppColors.onSurfaceVariant),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Bấm "Đăng ký" ở ca bạn muốn làm. Ca chỉ được xếp khi quản lý duyệt; trong lúc chờ bạn có thể rút đăng ký. Chuyển tuần ở thanh phía trên để đăng ký tuần khác.',
            style: TextStyle(fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.controller,
    required this.day,
    required this.templates,
  });
  final DesktopScheduleController controller;
  final DateTime day;
  final List<WorkShiftTemplate> templates;

  @override
  Widget build(BuildContext context) {
    final isToday = day == controller.today;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${scheduleWeekdays[day.weekday - 1]} ${scheduleDm(day)}${isToday ? ' · Hôm nay' : ''}',
              key: Key('schedule-signup-day-${scheduleDateKey(day)}'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
            ),
            const SizedBox(height: 6),
            for (final t in templates)
              _ShiftRow(controller: controller, day: day, template: t),
          ],
        ),
      ),
    );
  }
}

class _ShiftRow extends StatelessWidget {
  const _ShiftRow({
    required this.controller,
    required this.day,
    required this.template,
  });
  final DesktopScheduleController controller;
  final DateTime day;
  final WorkShiftTemplate template;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final t = template;
    final key = '${t.id}-${scheduleDateKey(day)}';
    final mine = s.signUpFor(t, day);
    final rejected = s.wasRejected(t, day);
    final Widget status;
    if (mine != null) {
      status = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            mine.statusLabel,
            key: Key('schedule-signup-status-$key'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: mine.canWithdraw
                  ? AppColors.onSurfaceVariant
                  : AppColors.primary,
            ),
          ),
          if (mine.canWithdraw) ...[
            const SizedBox(width: 10),
            OutlinedButton(
              key: Key('schedule-withdraw-${mine.id}'),
              onPressed: s.busy ? null : () => s.withdrawSignUp(mine),
              child: const Text('Rút đăng ký'),
            ),
          ],
        ],
      );
    } else if (s.canSignUp(t, day)) {
      status = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rejected)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: Text(
                'Lần trước quản lý không duyệt',
                style: TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          FilledButton(
            key: Key('schedule-signup-$key'),
            onPressed: s.busy ? null : () => s.signUp(t, day),
            child: const Text('Đăng ký'),
          ),
        ],
      );
    } else {
      status = Text(
        rejected ? 'Quản lý không duyệt' : 'Đã qua',
        key: Key('schedule-signup-closed-$key'),
        style: TextStyle(
          color: rejected ? AppColors.error : AppColors.onSurfaceVariant,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${t.name}  ·  ${t.range} (${scheduleHoursText(t.hours)} giờ)',
              style: const TextStyle(fontSize: 14),
            ),
          ),
          status,
        ],
      ),
    );
  }
}
