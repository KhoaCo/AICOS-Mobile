import 'package:flutter/material.dart';

import '../../desktop/desktop_schedule_controller.dart';
import '../../models/work_schedule.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'schedule_format.dart';

/// Đăng ký ca: a grid of the branch's shifts against the days of the week. The employee picks the cells they want to work, checks the
/// slip on the right and sends it to the manager in one go. Nothing is scheduled until the manager approves each shift; until then a
/// sign-up can be taken back. What a cell says about a shift already signed up for comes from the Backend's own answer.
class ScheduleRegisterTab extends StatelessWidget {
  const ScheduleRegisterTab({required this.controller, super.key});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    if (s.templates.isEmpty) {
      return const DesktopPanel(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Text(
            'Chi nhánh chưa có ca làm nào để đăng ký. Nhờ quản lý tạo ca.',
            key: Key('schedule-signup-no-templates'),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 1000;
        final grid = _GridCard(controller: s);
        final slip = _SlipCard(controller: s);
        return SingleChildScrollView(
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: grid),
                    const SizedBox(width: 12),
                    SizedBox(width: 340, child: slip),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [grid, const SizedBox(height: 12), slip],
                ),
        );
      },
    );
  }
}

class _GridCard extends StatelessWidget {
  const _GridCard({required this.controller});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final days = s.weekDays;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Chọn ca muốn đăng ký',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                OutlinedButton.icon(
                  key: const Key('schedule-copy-last-week'),
                  onPressed: s.busy ? null : s.copyLastWeek,
                  icon: const Icon(Icons.copy_all_outlined, size: 18),
                  label: const Text('Sao chép tuần trước'),
                ),
                OutlinedButton(
                  key: const Key('schedule-draft-clear'),
                  onPressed: s.busy || s.draftPicks.isEmpty
                      ? null
                      : s.clearDraft,
                  child: const Text('Xóa chọn'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _WeekStrip(controller: s),
            const SizedBox(height: 10),
            Table(
              columnWidths: const {0: FixedColumnWidth(124)},
              defaultColumnWidth: const FlexColumnWidth(),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    const SizedBox.shrink(),
                    for (final d in days) _DayHeader(day: d, today: s.today),
                  ],
                ),
                for (final t in s.templates.where((t) => t.isActive))
                  TableRow(
                    children: [
                      _ShiftLabel(controller: s, template: t),
                      for (final d in days)
                        _Cell(controller: s, template: t, day: d),
                    ],
                  ),
                TableRow(
                  children: [
                    const _TotalLabel(),
                    for (final d in days)
                      _DayTotal(day: d, hours: s.hoursOn(d)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            const _Legend(),
          ],
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day, required this.today});
  final DateTime day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final isToday = day == today;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            Text(
              scheduleWeekdays[day.weekday - 1],
              key: Key('schedule-signup-day-${scheduleDateKey(day)}'),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: isToday ? AppColors.primary : AppColors.onSurface,
              ),
            ),
            Text(
              isToday ? '${scheduleDm(day)} · nay' : scheduleDm(day),
              style: TextStyle(
                fontSize: 12,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                color: isToday ? AppColors.primary : AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the week holds, as counts that double as the key to the colours of the cells.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.controller});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final given = s.assignments.where((a) => a.counts).length;
    Widget pill(Key key, Color color, Color ink, String label, int count) =>
        Container(
          key: key,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$label · $count ca',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
        );
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        pill(
          const Key('schedule-strip-given'),
          AppColors.tertiaryFixed,
          AppColors.tertiary,
          'Đã xếp',
          given,
        ),
        pill(
          const Key('schedule-strip-waiting'),
          AppColors.secondaryFixed,
          AppColors.onSecondaryContainer,
          'Chờ duyệt',
          s.pendingSignUps.length,
        ),
        pill(
          const Key('schedule-strip-picked'),
          AppColors.primaryContainer,
          AppColors.onPrimary,
          'Đang chọn',
          s.draftPicks.length,
        ),
      ],
    );
  }
}

class _ShiftLabel extends StatelessWidget {
  const _ShiftLabel({required this.controller, required this.template});
  final DesktopScheduleController controller;
  final WorkShiftTemplate template;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final t = template;
    final full = s.rowPicked(t);
    final canRow = full || s.weekDays.any((d) => s.canPick(t, d));
    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.name,
            style: const TextStyle(fontWeight: FontWeight.w800),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            '${t.range} · ${scheduleHoursText(t.hours)}h',
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          TextButton(
            key: Key('schedule-row-${t.id}'),
            onPressed: s.busy || !canRow ? null : () => s.toggleRow(t),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 24),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
            ),
            child: Text(
              full ? 'Bỏ cả hàng' : 'Chọn cả tuần',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalLabel extends StatelessWidget {
  const _TotalLabel();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 6),
    child: Text(
      'Giờ trong ngày',
      style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
    ),
  );
}

/// The hours the employee would work on a day once the slip is sent, so a long or empty day shows at a glance.
class _DayTotal extends StatelessWidget {
  const _DayTotal({required this.day, required this.hours});
  final DateTime day;
  final double hours;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      hours == 0 ? '—' : '${scheduleHoursText(hours)} giờ',
      key: Key('schedule-day-hours-${scheduleDateKey(day)}'),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12,
        fontWeight: hours == 0 ? FontWeight.w500 : FontWeight.w800,
        color: hours == 0 ? AppColors.outline : AppColors.onSurface,
      ),
    ),
  );
}

/// One shift on one day. Its look and what a tap does depend on what the Backend says about it and on the slip.
class _Cell extends StatelessWidget {
  const _Cell({
    required this.controller,
    required this.template,
    required this.day,
  });
  final DesktopScheduleController controller;
  final WorkShiftTemplate template;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final t = template;
    final mine = s.signUpFor(t, day);
    final rejected = s.wasRejected(t, day);
    final String label;
    final String tip;
    final Color fill, ink;
    Color? border;
    IconData? icon;
    VoidCallback? onTap;
    if (mine != null) {
      final scheduled = mine.counts;
      label = scheduled ? 'Đã xếp' : 'Chờ duyệt';
      tip = scheduled ? 'Quản lý đã xếp bạn vào ca này.' : 'Đã gửi, đang chờ quản lý duyệt. Rút ở phiếu bên cạnh nếu không làm nữa.';
      fill = scheduled ? AppColors.tertiaryFixed : AppColors.secondaryFixed;
      ink = scheduled ? AppColors.tertiary : AppColors.onSecondaryContainer;
      icon = scheduled ? Icons.check_circle_outline : Icons.hourglass_top;
    } else if (s.inDraft(t, day)) {
      label = 'Đã chọn';
      tip = 'Có trong phiếu, chưa gửi. Bấm để bỏ chọn.';
      fill = AppColors.primaryContainer;
      ink = AppColors.onPrimary;
      icon = Icons.check;
      onTap = s.busy ? null : () => s.toggleDraft(t, day);
    } else if (s.canSignUp(t, day) && s.takenOver(t, day)) {
      label = 'Có người thay';
      tip = 'Ca này đã có người nhận thay bạn và quản lý đã duyệt, không đăng ký lại được.';
      fill = AppColors.surfaceContainerHigh;
      ink = AppColors.onSurfaceVariant;
    } else if (s.canSignUp(t, day) && s.isFull(t, day)) {
      label = 'Đủ người';
      tip =
          'Ca này đã đủ ${t.neededFor(s.role)} người cùng vị trí với bạn, không đăng ký thêm được.';
      fill = AppColors.surfaceContainerHigh;
      ink = AppColors.onSurfaceVariant;
    } else if (s.canPick(t, day)) {
      label = rejected ? 'Chọn lại' : '+ Chọn';
      tip = rejected
          ? 'Lần trước quản lý không duyệt ca này. Bấm để chọn lại.'
          : 'Bấm để thêm ca này vào phiếu.';
      fill = AppColors.surfaceContainerLowest;
      ink = rejected ? AppColors.error : AppColors.primary;
      border = rejected ? AppColors.error : AppColors.outline;
      onTap = s.busy ? null : () => s.toggleDraft(t, day);
    } else if (s.canSignUp(t, day)) {
      label = 'Trùng giờ';
      tip = 'Bạn đã có ca khác trùng giờ với ca này trong ngày.';
      fill = AppColors.surfaceContainerHigh;
      ink = AppColors.onSurfaceVariant;
    } else {
      label = rejected ? 'Không duyệt' : 'Đã qua';
      tip = rejected
          ? 'Quản lý không duyệt ca này, và ca đã hết giờ đăng ký.'
          : 'Ca này đã qua, không đăng ký được nữa.';
      fill = AppColors.surfaceContainer;
      ink = rejected ? AppColors.error : AppColors.outline;
    }
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Tooltip(
        message: tip,
        child: Material(
          color: fill,
          shape: StadiumBorder(
            side: border == null
                ? BorderSide.none
                : BorderSide(color: border, width: 1.2),
          ),
          child: InkWell(
            key: Key('schedule-cell-${t.id}-${scheduleDateKey(day)}'),
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Container(
              height: 40,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 14, color: ink),
                      const SizedBox(width: 3),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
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
  Widget build(BuildContext context) {
    Widget dot(Color c, String text, {Color? border}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: border == null ? null : Border.all(color: border),
          ),
        ),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 12)),
      ],
    );
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        dot(
          AppColors.surfaceContainerLowest,
          'Còn trống',
          border: AppColors.outline,
        ),
        dot(AppColors.surfaceContainerHigh, 'Trùng giờ / đã qua'),
      ],
    );
  }
}

/// On an empty slip: what the week already holds and what last week held, with a button that picks the same shifts again.
class _RepeatLastWeek extends StatelessWidget {
  const _RepeatLastWeek({required this.controller});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final held = s.assignments.where((a) => a.counts).toList();
    final before = s.lastWeekShifts;
    const muted = TextStyle(color: AppColors.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (held.isNotEmpty)
          Text(
            'Tuần này bạn đã có ${held.length} ca (${scheduleHoursText(held.fold(0.0, (v, a) => v + a.hours))} giờ).',
            key: const Key('schedule-slip-this-week'),
            style: muted,
          ),
        if (before.isEmpty)
          const Text(
            'Tuần trước bạn không có ca nào để chép lại.',
            key: Key('schedule-slip-last-week'),
            style: muted,
          )
        else ...[
          Text(
            'Tuần trước bạn làm ${before.length} ca (${scheduleHoursText(s.lastWeekHours)} giờ).',
            key: const Key('schedule-slip-last-week'),
            style: muted,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const Key('schedule-slip-copy'),
              onPressed: s.busy ? null : s.copyLastWeek,
              icon: const Icon(Icons.copy_all_outlined, size: 18),
              label: const Text('Chọn lại các ca đó'),
            ),
          ),
        ],
      ],
    );
  }
}

/// The slip on the right: the picks of the week, the sign-ups waiting for the manager, the hours, and the button that sends it.
class _SlipCard extends StatelessWidget {
  const _SlipCard({required this.controller});
  final DesktopScheduleController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final picks = s.draftPicks;
    final pending = s.pendingSignUps;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Phiếu đăng ký gửi quản lý',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
                _Chip(
                  picks.isEmpty ? 'Chưa chọn ca' : 'Bản nháp',
                  picks.isEmpty
                      ? AppColors.surfaceContainerHigh
                      : AppColors.primaryFixed,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (picks.isEmpty) ...[
              const Text(
                'Bấm vào các ô "+ Chọn" ở bảng để thêm ca vào phiếu. Ca chỉ được xếp khi quản lý duyệt.',
                key: Key('schedule-draft-empty'),
                style: TextStyle(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              _RepeatLastWeek(controller: s),
            ],
            for (final p in picks) _PickRow(controller: s, pick: p),
            if (pending.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Đã gửi, chờ quản lý duyệt',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              for (final a in pending)
                _PendingRow(controller: s, assignment: a),
            ],
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: _Tile(
                    label: 'Ca đang chọn',
                    value: '${picks.length}',
                    valueKey: const Key('schedule-draft-count'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Tile(
                    label: 'Tổng giờ tuần',
                    value: '${scheduleHoursText(s.projectedHours)} giờ',
                    valueKey: const Key('schedule-draft-hours'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Tổng giờ tính cả ca đã xếp và ca chờ duyệt. Mỗi ca không được trùng giờ nhau.',
              style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('schedule-draft-submit'),
              onPressed: s.busy || picks.isEmpty ? null : s.submitDraft,
              child: Text(
                picks.isEmpty
                    ? 'Gửi quản lý duyệt'
                    : 'Gửi quản lý duyệt (${picks.length} ca)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({required this.controller, required this.pick});
  final DesktopScheduleController controller;
  final DraftPick pick;

  @override
  Widget build(BuildContext context) {
    final s = controller;
    final t = pick.template;
    final id = '${t.id}-${scheduleDateKey(pick.date)}';
    final error = s.draftErrors[s.pickKeyOf(pick)];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: error == null ? null : Border.all(color: AppColors.error),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${scheduleWeekdays[pick.date.weekday - 1]} (${scheduleDm(pick.date)}) · ${t.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${t.range} · ${scheduleHoursText(t.hours)} giờ',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if (error != null)
                  Text(
                    error,
                    key: Key('schedule-draft-error-$id'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.error,
                    ),
                  ),
              ],
            ),
          ),
          if (pick.date.weekday >= DateTime.saturday)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: _Chip('Cuối tuần', AppColors.secondaryFixed),
            ),
          IconButton(
            key: Key('schedule-draft-remove-$id'),
            tooltip: 'Bỏ ca này khỏi phiếu',
            visualDensity: VisualDensity.compact,
            onPressed: s.busy ? null : () => s.removeDraft(pick),
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}

class _PendingRow extends StatelessWidget {
  const _PendingRow({required this.controller, required this.assignment});
  final DesktopScheduleController controller;
  final ShiftAssignment assignment;

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${scheduleWeekdays[a.date.weekday - 1]} (${scheduleDm(a.date)}) · ${a.shiftName}',
              key: Key('schedule-pending-${a.id}'),
            ),
          ),
          TextButton(
            key: Key('schedule-withdraw-${a.id}'),
            onPressed: controller.busy
                ? null
                : () => controller.withdrawSignUp(a),
            child: const Text('Rút'),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.value,
    required this.valueKey,
  });
  final String label, value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(10),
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
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}
