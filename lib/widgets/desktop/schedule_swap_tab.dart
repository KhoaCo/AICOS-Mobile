import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../models/work_schedule.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'schedule_format.dart';

/// Replacement shifts: the ones the employee asked colleagues to take, and the ones colleagues are asked to take.
class ScheduleSwapTab extends StatelessWidget {
  const ScheduleSwapTab({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final requests = _SwapSection(
      title: 'Yêu cầu nhờ người thay của tôi',
      emptyKey: 'schedule-no-requests',
      empty: 'Bạn chưa nhờ ai nhận ca nào trong tuần này.',
      rows: [
        for (final r in s.requestedByMe)
          _SwapRow(controller: s, shift: r, mine: true),
      ],
    );
    final open = _SwapSection(
      title: 'Ca đang cần người nhận',
      emptyKey: 'schedule-no-open',
      empty: 'Tuần này chưa có ca nào đang cần người nhận.',
      rows: [
        for (final r in s.forColleagues)
          _SwapRow(controller: s, shift: r, mine: false),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) => ListView(
        children: [
          const _Hint(),
          const SizedBox(height: 12),
          if (box.maxWidth < 1000) ...[
            open,
            const SizedBox(height: 12),
            requests,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: open),
                const SizedBox(width: 12),
                Expanded(child: requests),
              ],
            ),
        ],
      ),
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
            'Xin nghỉ: vào "Lịch làm của tôi", bấm ô ca rồi chọn "Xin nghỉ ca này". Muốn có người làm thay mà vẫn giữ ca đến khi Quản lý duyệt: chọn "Nhờ đồng nghiệp nhận ca".',
            style: TextStyle(fontSize: 13),
          ),
        ),
      ],
    ),
  );
}

class _SwapSection extends StatelessWidget {
  const _SwapSection({
    required this.title,
    required this.emptyKey,
    required this.empty,
    required this.rows,
  });
  final String title, emptyKey, empty;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => DesktopPanel(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty) Text(empty, key: Key(emptyKey)) else ...rows,
        ],
      ),
    ),
  );
}

class _SwapRow extends StatelessWidget {
  const _SwapRow({
    required this.controller,
    required this.shift,
    required this.mine,
  });
  final DesktopScheduleController controller;
  final ReplacementShift shift;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final r = shift;
    final s = controller;
    return Container(
      key: Key('schedule-swap-${r.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${scheduleWeekdays[r.date.weekday - 1]} ${scheduleDm(r.date)} · ${r.shiftName} ${r.range} (${scheduleHoursText(r.hours)} giờ)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (r.originalEmployeeName != null && !mine)
                  Text(
                    'Thay cho ${r.originalEmployeeName}',
                    style: const TextStyle(fontSize: 12),
                  ),
                if (r.reason.isNotEmpty)
                  Text(
                    'Lý do: ${r.reason}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: [
                    DesktopChip(r.statusLabel),
                    DesktopChip('${r.applications} người đăng ký'),
                    if (r.iApplied)
                      const DesktopChip(
                        'Bạn đã đăng ký',
                        color: AppColors.tertiaryFixed,
                        onColor: AppColors.tertiary,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (mine && r.open)
            OutlinedButton(
              key: Key('schedule-retract-${r.id}'),
              onPressed: s.busy ? null : () => s.retract(r),
              child: const Text('Rút yêu cầu'),
            )
          else if (!mine && r.open && r.iApplied)
            OutlinedButton(
              key: Key('schedule-withdraw-${r.id}'),
              onPressed: s.busy ? null : () => s.withdraw(r),
              child: const Text('Rút đăng ký'),
            )
          else if (!mine && r.open)
            FilledButton(
              key: Key('schedule-register-${r.id}'),
              onPressed: s.busy ? null : () => s.register(r, ''),
              child: const Text('Đăng ký nhận ca'),
            ),
        ],
      ),
    );
  }
}
