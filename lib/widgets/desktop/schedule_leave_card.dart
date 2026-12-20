import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../models/work_schedule.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'schedule_format.dart';

/// "Xin nghỉ cả ngày": only for a full-time employee, whose schedule the manager makes. The employee picks a day and says why; the
/// manager approves it (the day becomes a paid leave day and the shifts of that day are released) or rejects it with a reason.
class ScheduleLeaveCard extends StatefulWidget {
  const ScheduleLeaveCard({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  State<ScheduleLeaveCard> createState() => _ScheduleLeaveCardState();
}

class _ScheduleLeaveCardState extends State<ScheduleLeaveCard> {
  DateTime? _day;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  String _dayLabel(DateTime d, DateTime today) {
    final text = '${scheduleWeekdays[d.weekday - 1]} ${scheduleDm(d)}';
    return d == today ? 'Hôm nay · $text' : text;
  }

  Future<void> _send(DesktopScheduleController s) async {
    final day = _day;
    if (day == null || _reason.text.trim().isEmpty) return;
    final sent = await s.askLeave(day, _reason.text.trim());
    if (sent && mounted) {
      setState(() {
        _day = null;
        _reason.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.controller;
    final days = s.leaveDays;
    final day = days.contains(_day) ? _day : null;
    final canSend = day != null && _reason.text.trim().isNotEmpty && !s.busy;
    return Container(
      key: const Key('schedule-leave-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Xin nghỉ cả ngày',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          const SizedBox(height: 4),
          const Text(
            'Quản lý duyệt thì ngày đó tính là nghỉ có lương và các ca của ngày đó được gỡ khỏi lịch của bạn.',
            style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<DateTime>(
            key: const Key('schedule-leave-day'),
            initialValue: day,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Ngày muốn nghỉ',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              for (final d in days)
                DropdownMenuItem(value: d, child: Text(_dayLabel(d, s.today))),
            ],
            onChanged: (d) => setState(() => _day = d),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('schedule-leave-reason'),
            controller: _reason,
            maxLength: 300,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Lý do',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('schedule-leave-send'),
              onPressed: canSend ? () => _send(s) : null,
              child: const Text('Gửi đơn xin nghỉ'),
            ),
          ),
          if (s.leaves.isNotEmpty) ...[
            const Divider(height: 24),
            for (final l in s.leaves) _LeaveRow(controller: s, leave: l),
          ],
        ],
      ),
    );
  }
}

class _LeaveRow extends StatelessWidget {
  const _LeaveRow({required this.controller, required this.leave});
  final DesktopScheduleController controller;
  final LeaveRequestItem leave;

  @override
  Widget build(BuildContext context) {
    final l = leave;
    final color = l.approved
        ? AppColors.secondaryFixed
        : l.pending
        ? AppColors.surfaceContainerHigh
        : AppColors.errorContainer;
    return Padding(
      key: Key('schedule-leave-${l.id}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${scheduleWeekdays[l.date.weekday - 1]} ${scheduleDm(l.date)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  l.reason,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if (l.reviewNote != null)
                  Text(
                    'Quản lý: ${l.reviewNote}',
                    key: Key('schedule-leave-note-${l.id}'),
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              DesktopChip(l.statusLabel, color: color),
              if (l.pending)
                TextButton(
                  key: Key('schedule-leave-withdraw-${l.id}'),
                  onPressed: controller.busy
                      ? null
                      : () => controller.withdrawLeave(l),
                  child: const Text('Rút đơn'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
