import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../models/work_schedule.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'schedule_format.dart';
import 'schedule_leave_card.dart';

/// What the employee asks for on the form.
enum _Mode {
  replace('Nhờ người thay'),
  leave('Xin nghỉ ca');

  const _Mode(this.label);
  final String label;
}

/// Which requests the history lists.
enum _History {
  all('Tất cả'),
  replace('Nhờ người thay'),
  leave('Xin nghỉ');

  const _History(this.label);
  final String label;
}

/// Đổi ca / Xin nghỉ: a form to ask colleagues to take one of the employee's shifts, or to say the employee cannot work it, the requests
/// already made this week, and the shifts colleagues are looking for somebody to take. Everything comes from the Backend's own answers:
/// a replacement request waits for the manager, while "xin nghỉ" tells the manager the shift will not be worked.
class ScheduleSwapTab extends StatefulWidget {
  const ScheduleSwapTab({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  State<ScheduleSwapTab> createState() => _ScheduleSwapTabState();
}

class _ScheduleSwapTabState extends State<ScheduleSwapTab> {
  _Mode _mode = _Mode.replace;
  _History _history = _History.all;
  String? _picked;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  /// The shifts of the week the employee can still ask about, in the order of the week. A shift already offered to colleagues is not
  /// offered again for a replacement.
  List<ShiftAssignment> _candidates(DesktopScheduleController s) {
    final asked = {
      for (final r in s.requestedByMe)
        if (r.open) r.originalAssignmentId,
    };
    return [
      for (final a in s.assignments)
        if (s.canHandBackNow(a) &&
            !(_mode == _Mode.replace && asked.contains(a.id)))
          a,
    ]..sort((a, b) {
      final byDay = a.date.compareTo(b.date);
      return byDay != 0 ? byDay : a.start.compareTo(b.start);
    });
  }

  Future<bool> _confirmLeave(ShiftAssignment a) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Xin nghỉ ca này?'),
          content: Text(
            '${scheduleWeekdays[a.date.weekday - 1]} ${scheduleDm(a.date)} · ${a.shiftName} ${a.range}.\n'
            'Ca này sẽ không còn tính cho bạn và quản lý sẽ tìm người thay. Bạn không tự hoàn lại được.',
          ),
          actions: [
            TextButton(
              key: const Key('schedule-leave-cancel'),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Đóng'),
            ),
            FilledButton(
              key: const Key('schedule-leave-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xin nghỉ ca này'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _submit(DesktopScheduleController s, ShiftAssignment a) async {
    final reason = _reason.text.trim();
    if (_mode == _Mode.leave && !await _confirmLeave(a)) return;
    final sent = _mode == _Mode.replace
        ? await s.askForReplacement(a, reason)
        : await s.decline(a, reason);
    if (sent && mounted) _reset();
  }

  void _reset() => setState(() {
    _picked = null;
    _reason.clear();
  });

  @override
  Widget build(BuildContext context) {
    final s = widget.controller;
    final form = _FormCard(
      controller: s,
      mode: _mode,
      candidates: _candidates(s),
      picked: _picked,
      reason: _reason,
      onMode: (m) => setState(() {
        _mode = m;
        _picked = null;
      }),
      onPick: (id) => setState(() => _picked = id),
      onReason: () => setState(() {}),
      onReset: _reset,
      onSubmit: (a) => _submit(s, a),
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.canAskLeave) ...[
          ScheduleLeaveCard(controller: s),
          const SizedBox(height: 12),
        ],
        _Summary(controller: s),
        const SizedBox(height: 12),
        _HistoryCard(
          controller: s,
          filter: _history,
          onFilter: (f) => setState(() => _history = f),
        ),
        const SizedBox(height: 12),
        _SwapSection(
          title: 'Ca đang cần người nhận',
          emptyKey: 'schedule-no-open',
          empty: 'Tuần này chưa có ca nào đang cần người nhận.',
          rows: [
            for (final r in s.forColleagues)
              _SwapRow(controller: s, shift: r, mine: false),
          ],
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: box.maxWidth < 1000
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [form, const SizedBox(height: 12), side],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: form),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: side),
                ],
              ),
      ),
    );
  }
}

/// "Tạo yêu cầu mới": what to ask, which shift, why, and the button that sends it.
class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.controller,
    required this.mode,
    required this.candidates,
    required this.picked,
    required this.reason,
    required this.onMode,
    required this.onPick,
    required this.onReason,
    required this.onReset,
    required this.onSubmit,
  });
  final DesktopScheduleController controller;
  final _Mode mode;
  final List<ShiftAssignment> candidates;
  final String? picked;
  final TextEditingController reason;
  final ValueChanged<_Mode> onMode;
  final ValueChanged<String> onPick;
  final VoidCallback onReason, onReset;
  final ValueChanged<ShiftAssignment> onSubmit;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final chosen = candidates.where((a) => a.id == picked).firstOrNull;
    final ready = chosen != null && reason.text.trim().isNotEmpty && !s.busy;
    final soon = chosen == null ? null : s.untilStart(chosen);
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Tạo yêu cầu mới',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in _Mode.values)
                      ChoiceChip(
                        key: Key('schedule-swap-mode-${m.name}'),
                        label: Text(m.label),
                        selected: mode == m,
                        showCheckmark: false,
                        selectedColor: AppColors.primaryContainer,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: mode == m ? Colors.white : AppColors.onSurface,
                        ),
                        onSelected: (_) => onMode(m),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              mode == _Mode.replace
                  ? 'Bạn vẫn làm ca này cho đến khi quản lý duyệt người nhận thay. Chưa ai nhận thì bạn rút yêu cầu được.'
                  : 'Báo cho quản lý biết bạn không làm ca này. Ca không còn tính cho bạn ngay và quản lý sẽ tìm người thay.',
              key: const Key('schedule-swap-mode-note'),
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const Divider(height: 24),
            const Text(
              'Ca của bạn',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (candidates.isEmpty)
              Text(
                mode == _Mode.replace
                    ? 'Tuần này bạn không có ca nào để nhờ người thay. Đổi tuần ở trên nếu cần.'
                    : 'Tuần này bạn không có ca nào để xin nghỉ. Đổi tuần ở trên nếu cần.',
                key: const Key('schedule-swap-none'),
                style: const TextStyle(color: AppColors.onSurfaceVariant),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in candidates)
                    _ShiftTile(
                      assignment: a,
                      selected: a.id == picked,
                      onTap: () => onPick(a.id),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            const Text('Lý do', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            TextField(
              key: const Key('schedule-swap-reason'),
              controller: reason,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) => onReason(),
              decoration: InputDecoration(
                hintText: mode == _Mode.replace
                    ? 'Vì sao bạn cần người thay (ví dụ: bận việc gia đình)'
                    : 'Vì sao bạn xin nghỉ ca này (quản lý sẽ thấy)',
                border: const OutlineInputBorder(),
              ),
            ),
            if (soon != null && soon < const Duration(hours: 4))
              _Notice(
                key: const Key('schedule-swap-soon'),
                text: soon <= Duration.zero
                    ? 'Ca này đã bắt đầu. Quản lý khó kịp tìm người thay.'
                    : 'Ca bắt đầu sau ${_duration(soon)}. Nên báo sớm hơn để quản lý kịp tìm người thay.',
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: const Key('schedule-swap-submit'),
                  onPressed: ready ? () => onSubmit(chosen) : null,
                  child: Text(
                    mode == _Mode.replace
                        ? 'Gửi yêu cầu nhờ thay'
                        : 'Xin nghỉ ca này',
                  ),
                ),
                OutlinedButton(
                  key: const Key('schedule-swap-reset'),
                  onPressed: s.busy ? null : onReset,
                  child: const Text('Làm mới'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "2 giờ 30 phút", "3 giờ", "45 phút".
String _duration(Duration d) {
  final hours = d.inHours, minutes = d.inMinutes % 60;
  if (hours == 0) return '$minutes phút';
  return minutes == 0 ? '$hours giờ' : '$hours giờ $minutes phút';
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.secondaryFixed,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ],
    ),
  );
}

/// One shift of the employee the form can be about.
class _ShiftTile extends StatelessWidget {
  const _ShiftTile({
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
    return Material(
      color: selected
          ? AppColors.primaryContainer
          : AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('schedule-swap-pick-${a.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 170),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primaryContainer : AppColors.outline,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${scheduleWeekdays[a.date.weekday - 1]} (${scheduleDm(a.date)}) · ${a.shiftName}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.onSurface,
                ),
              ),
              Text(
                '${a.range} · ${scheduleHoursText(a.hours)} giờ · ${a.statusLabel}',
                style: TextStyle(
                  fontSize: 12,
                  color: selected ? Colors.white70 : AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many requests wait and how many shifts the employee signed up to take.
class _Summary extends StatelessWidget {
  const _Summary({required this.controller});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final asked = s.requestedByMe.where((r) => r.open).length;
    final applied = s.forColleagues.where((r) => r.iApplied).length;
    return Row(
      children: [
        Expanded(
          child: _Figure(
            label: 'Đang nhờ người thay',
            value: '$asked',
            valueKey: const Key('schedule-swap-asked-count'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Figure(
            label: 'Ca bạn đăng ký nhận',
            value: '$applied',
            valueKey: const Key('schedule-swap-applied-count'),
          ),
        ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.valueKey,
  });
  final String label, value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          key: valueKey,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22),
        ),
      ],
    ),
  );
}

/// The requests of the week the employee made: replacement requests and shifts given up, newest day first.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.controller,
    required this.filter,
    required this.onFilter,
  });
  final DesktopScheduleController controller;
  final _History filter;
  final ValueChanged<_History> onFilter;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final rows = <({DateTime date, Widget row})>[
      if (filter != _History.leave)
        for (final r in s.requestedByMe)
          (date: r.date, row: _SwapRow(controller: s, shift: r, mine: true)),
      if (filter != _History.replace)
        for (final a in s.assignments)
          if (a.status == 'Declined') (date: a.date, row: _LeaveRow(a)),
    ]..sort((a, b) => b.date.compareTo(a.date));
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Yêu cầu của tôi (${rows.length})',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in _History.values)
                  ChoiceChip(
                    key: Key('schedule-swap-filter-${f.name}'),
                    label: Text(f.label),
                    selected: filter == f,
                    showCheckmark: false,
                    selectedColor: AppColors.primaryContainer,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: filter == f ? Colors.white : AppColors.onSurface,
                    ),
                    onSelected: (_) => onFilter(f),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              const Text(
                'Chưa có yêu cầu nào trong tuần này.',
                key: Key('schedule-no-requests'),
                style: TextStyle(color: AppColors.onSurfaceVariant),
              )
            else
              for (final r in rows) r.row,
          ],
        ),
      ),
    );
  }
}

/// A shift the employee told the manager they will not work.
class _LeaveRow extends StatelessWidget {
  const _LeaveRow(this.assignment);
  final ShiftAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    return Container(
      key: Key('schedule-leave-${a.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${scheduleWeekdays[a.date.weekday - 1]} ${scheduleDm(a.date)} · ${a.shiftName} ${a.range}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (a.declineReason != null && a.declineReason!.isNotEmpty)
            Text(
              'Lý do: ${a.declineReason}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 4),
          const Wrap(
            spacing: 6,
            children: [
              DesktopChip('Xin nghỉ'),
              DesktopChip('Quản lý tìm người thay'),
            ],
          ),
        ],
      ),
    );
  }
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
      // The button sits under the text, so a narrow column with big text never pushes it out of the row.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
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
              if (mine &&
                  r.status == 'Filled' &&
                  r.approvedEmployeeName != null)
                Text(
                  'Người thay: ${r.approvedEmployeeName}',
                  key: Key('schedule-swap-filled-${r.id}'),
                  style: const TextStyle(fontSize: 12),
                ),
              if (mine && r.rejected)
                Container(
                  key: Key('schedule-swap-rejected-${r.id}'),
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    r.managerReason == null
                        ? 'Quản lý không duyệt, không ghi lý do. Ca vẫn là của bạn.'
                        : 'Lý do quản lý từ chối: ${r.managerReason}. Ca vẫn là của bạn.',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onErrorContainer,
                    ),
                  ),
                )
              else if (r.managerReason != null)
                Text(
                  'Ghi chú quản lý: ${r.managerReason}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: [
                  if (mine) const DesktopChip('Nhờ người thay'),
                  if (mine && r.rejected)
                    const DesktopChip(
                      'Quản lý từ chối',
                      color: AppColors.errorContainer,
                      onColor: AppColors.onErrorContainer,
                    )
                  else if (mine && r.retracted)
                    const DesktopChip('Bạn đã rút yêu cầu')
                  else
                    DesktopChip(r.statusLabel),
                  if (r.open || r.applications > 0)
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
          if (r.open) const SizedBox(height: 8),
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
