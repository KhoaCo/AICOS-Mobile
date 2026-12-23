import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../models/work_schedule.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'schedule_format.dart';

/// The week in three numbers: shifts, hours and shifts waiting for the employee's answer.
class ScheduleFigures extends StatelessWidget {
  const ScheduleFigures({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    return Row(
      children: [
        _Figure(
          keyName: 'schedule-week-count',
          value: '${s.counting.length}',
          label: 'ca trong tuần',
          icon: Icons.event_available_outlined,
        ),
        const SizedBox(width: 10),
        _Figure(
          keyName: 'schedule-week-hours',
          value: scheduleHoursText(s.weekHours),
          label: 'giờ làm',
          icon: Icons.schedule_outlined,
        ),
        const SizedBox(width: 10),
        _Figure(
          keyName: 'schedule-week-pending',
          value: '${s.toConfirm.length}',
          label: 'ca chờ bạn xác nhận',
          icon: Icons.pending_actions_outlined,
          highlight: s.toConfirm.isNotEmpty,
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.keyName,
    required this.value,
    required this.label,
    required this.icon,
    this.highlight = false,
  });
  final String keyName, value, label;
  final IconData icon;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.secondaryFixed
            : AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(icon, size: 26, color: AppColors.primaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  key: Key(keyName),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The shift picked in the grid, with what the employee can do about it. Until one is picked it shows the next shift to come, so the
/// card is never empty while the week still has work in it; a week with no shift offers to sign up for one.
class ScheduleSelectionPanel extends StatelessWidget {
  const ScheduleSelectionPanel({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final picked = s.selected;
    final a = picked ?? s.upcoming;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              picked == null && a != null
                  ? 'Ca sắp tới của bạn'
                  : 'Ca đang chọn',
              key: const Key('schedule-selection-title'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 10),
            if (a != null) ...[
              if (picked == null) _Countdown(assignment: a, now: s.now),
              _AssignmentDetail(assignment: a, controller: s),
            ] else if (s.assignments.isEmpty) ...[
              const Text(
                'Tuần này Quản lý chưa xếp ca cho bạn. Bấm mũi tên để xem tuần khác.',
                key: Key('schedule-empty-week'),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  key: const Key('schedule-empty-register'),
                  onPressed: () => s.setTab(ScheduleTab.register),
                  icon: const Icon(Icons.event_available_outlined, size: 18),
                  label: const Text('Đăng ký ca'),
                ),
              ),
            ] else
              const Text(
                'Tuần này không còn ca sắp tới. Bấm một ô trong bảng để xem ca đã làm.',
                key: Key('schedule-no-upcoming'),
                style: TextStyle(color: AppColors.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

/// How long until the shift starts, or that it is on now.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.assignment, required this.now});
  final ShiftAssignment assignment;
  final DateTime now;

  static String _span(Duration d) {
    final days = d.inDays, hours = d.inHours % 24, minutes = d.inMinutes % 60;
    if (days > 0) return hours == 0 ? '$days ngày' : '$days ngày $hours giờ';
    if (d.inHours > 0) {
      return minutes == 0
          ? '${d.inHours} giờ'
          : '${d.inHours} giờ $minutes phút';
    }
    return '${d.inMinutes.clamp(1, 59)} phút';
  }

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    final left = a.date.add(Duration(minutes: a.start)).difference(now);
    final started = left <= Duration.zero;
    return Container(
      key: const Key('schedule-countdown'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: started ? AppColors.tertiaryFixed : AppColors.secondaryFixed,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            started ? Icons.play_circle_outline : Icons.schedule_outlined,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              started
                  ? 'Đang diễn ra · kết thúc lúc ${scheduleClock(a.end)}'
                  : 'Bắt đầu sau ${_span(left)}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// What needs the employee: the shifts waiting for an answer, and how many shifts colleagues are asked to take.
class ScheduleAttentionPanel extends StatelessWidget {
  const ScheduleAttentionPanel({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final open = s.forColleagues.length;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Cần bạn xử lý',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 10),
            if (s.toConfirm.isEmpty)
              const Text(
                'Không có ca nào đang chờ bạn xác nhận.',
                key: Key('schedule-nothing-pending'),
                style: TextStyle(color: AppColors.onSurfaceVariant),
              ),
            for (final p in s.toConfirm) ...[
              _PendingRow(assignment: p, controller: s),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    open == 0
                        ? 'Tuần này chưa có ca nào đang cần người nhận.'
                        : '$open ca đang cần người nhận.',
                    key: const Key('schedule-open-count'),
                  ),
                ),
                if (open > 0)
                  TextButton(
                    key: const Key('schedule-go-swap'),
                    onPressed: () => s.setTab(ScheduleTab.swap),
                    child: const Text('Xem và đăng ký'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({required this.assignment, required this.controller});
  final ShiftAssignment assignment;
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${scheduleWeekdays[a.date.weekday - 1]} ${scheduleDm(a.date)} · ${a.shiftName} ${a.range}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            key: Key('schedule-open-${a.id}'),
            onPressed: () => controller.select(a.id),
            child: const Text('Xem'),
          ),
        ],
      ),
    );
  }
}

class _AssignmentDetail extends StatelessWidget {
  const _AssignmentDetail({required this.assignment, required this.controller});
  final ShiftAssignment assignment;
  final DesktopScheduleController controller;

  Future<String?> _askReason(
    BuildContext context, {
    required String title,
    required String hint,
    required String confirm,
  }) => showDialog<String>(
    context: context,
    builder: (context) =>
        _ReasonDialog(title: title, hint: hint, confirm: confirm),
  );

  Future<void> _askReplacement(BuildContext context) async {
    final reason = await _askReason(
      context,
      title: 'Nhờ đồng nghiệp nhận ca',
      hint: 'Lý do bạn cần người thay (ví dụ: bận việc gia đình)',
      confirm: 'Gửi yêu cầu',
    );
    if (reason != null) {
      await controller.askForReplacement(assignment, reason);
    }
  }

  Future<void> _decline(BuildContext context) async {
    final reason = await _askReason(
      context,
      title: 'Không làm được ca này',
      hint: 'Lý do xin nghỉ ca (Quản lý sẽ thấy)',
      confirm: 'Báo không làm được',
    );
    if (reason != null) await controller.decline(assignment, reason);
  }

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    final s = controller;
    final asked = s.requestFor(a);
    final lines = <(String, String)>[
      ('Ca', a.shiftName),
      (
        'Ngày',
        '${scheduleWeekdays[a.date.weekday - 1]} ${scheduleDm(a.date)}/${a.date.year}',
      ),
      ('Giờ', '${a.range} (${scheduleHoursText(a.hours)} giờ)'),
      ('Trạng thái', a.statusLabel),
      if (a.isReplacement) ('Loại', 'Ca thay thế'),
      if (a.declineReason != null) ('Lý do từ chối', a.declineReason!),
      if (asked != null && asked.open)
        (
          'Nhờ người thay',
          'Đang chờ quản lý duyệt · ${asked.applications} người đăng ký',
        ),
    ];
    return Column(
      key: const Key('schedule-detail'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(
                    line.$1,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    line.$2,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        if (asked != null && asked.rejected)
          Container(
            key: Key('schedule-detail-rejected-${asked.id}'),
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              asked.managerReason == null
                  ? 'Quản lý từ chối yêu cầu nhờ người thay, không ghi lý do. Ca vẫn là của bạn.'
                  : 'Quản lý từ chối yêu cầu nhờ người thay. Lý do: ${asked.managerReason}. Ca vẫn là của bạn.',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.onErrorContainer,
              ),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (a.canConfirm)
              FilledButton(
                key: const Key('schedule-confirm'),
                onPressed: s.busy ? null : () => s.confirm(a),
                child: const Text('Xác nhận ca này'),
              ),
            if (a.canWithdraw)
              OutlinedButton(
                key: const Key('schedule-withdraw-registration'),
                onPressed: s.busy ? null : () => s.withdrawSignUp(a),
                child: const Text('Rút đăng ký ca này'),
              ),
            if (a.canHandBack) ...[
              OutlinedButton(
                key: const Key('schedule-ask-replacement'),
                onPressed: s.busy ? null : () => _askReplacement(context),
                child: const Text('Nhờ đồng nghiệp nhận ca'),
              ),
              OutlinedButton(
                key: const Key('schedule-decline'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                ),
                onPressed: s.busy ? null : () => _decline(context),
                child: const Text('Xin nghỉ ca này'),
              ),
            ],
          ],
        ),
        if (!a.canConfirm && !a.canHandBack && !a.canWithdraw)
          const Text(
            'Ca này không còn thao tác nào.',
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
      ],
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.hint,
    required this.confirm,
  });
  final String title, hint, confirm;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 380,
      child: TextField(
        key: const Key('schedule-reason'),
        controller: _text,
        autofocus: true,
        maxLength: 500,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(
          hintText: widget.hint,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
    ),
    actions: [
      TextButton(
        key: const Key('schedule-reason-cancel'),
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
      FilledButton(
        key: const Key('schedule-reason-confirm'),
        onPressed: _text.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _text.text.trim()),
        child: Text(widget.confirm),
      ),
    ],
  );
}
