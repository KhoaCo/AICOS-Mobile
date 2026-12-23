import 'package:flutter/material.dart';

import '../../desktop/demo/demo_kitchen.dart';
import '../../desktop/desktop_kds_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../desktop/realtime/realtime_coordinator.dart';
import '../../theme/app_theme.dart';
import 'day_menu_button.dart';
import 'desktop_state_views.dart';
import 'kds_ticket_detail.dart';
import 'realtime_chip.dart';
import 'kds_ticket_tile.dart';

/// The Barista workspace body. The window width picks the layout; the controller (not these widgets) owns the selection and filters.
class KdsBoard extends StatelessWidget {
  const KdsBoard({required this.controller, this.realtime, super.key});

  final DesktopKdsController controller;
  final RealtimeCoordinator? realtime;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final size = DesktopSize.of(context);
      final c = controller;
      if (c.loading && c.tickets.isEmpty) {
        return const DesktopMessageView(
          icon: Icons.hourglass_empty,
          title: 'Đang tải phiếu pha chế…',
          busy: true,
        );
      }
      if (c.error != null && c.tickets.isEmpty) {
        return DesktopMessageView(
          icon: Icons.cloud_off_outlined,
          title: 'Chưa tải được phiếu',
          message: c.error,
          actionLabel: 'Thử lại',
          onAction: c.load,
        );
      }
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Toolbar(controller: c, size: size, realtime: realtime),
            if (c.error != null)
              DesktopBanner(
                message: c.error!,
                isError: true,
                actionLabel: 'Thử lại',
                onAction: c.load,
              ),
            if (c.uncertain != null)
              DesktopBanner(
                message: c.uncertain!,
                isError: true,
                actionLabel: 'Gửi lại đúng yêu cầu cũ',
                onAction: c.busy ? null : c.retryUncertain,
              ),
            if (c.hasMore)
              DesktopBanner(
                message:
                    'Chỉ hiển thị phiếu đầu tiên; còn phiếu khác chưa tải.',
                isError: true,
                actionLabel: 'Tải thêm',
                onAction: c.loading ? null : c.loadMore,
              ),
            if (c.problem != null)
              DesktopBanner(
                message: c.problem!,
                isError: true,
                onClose: c.dismissNotice,
              ),
            if (c.notice != null)
              DesktopBanner(message: c.notice!, onClose: c.dismissNotice),
            for (final slip in c.cancelSlips)
              _CancelSlip(
                slip: slip,
                onSeen: () => c.acknowledgeCancel(slip.ticketId),
              ),
            for (final slip in c.lineCancelSlips)
              _LineCancelSlip(
                slip: slip,
                onSeen: () => c.acknowledgeLineCancel(slip.ticketId),
              ),
            for (final change in c.tableChanges)
              _TableChangeSlip(
                change: change,
                onSeen: () => c.acknowledgeTableChange(change.ticketId),
              ),
            Expanded(
              child: switch (size) {
                DesktopSize.wide => _Wide(controller: c),
                DesktopSize.medium => _Medium(controller: c),
                DesktopSize.compact => _Compact(controller: c),
              },
            ),
          ],
        ),
      );
    },
  );
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.controller,
    required this.size,
    required this.realtime,
  });
  final DesktopKdsController controller;
  final DesktopSize size;
  final RealtimeCoordinator? realtime;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final title = const Text(
      'Hàng chờ pha chế',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
    );
    final tables = DropdownMenu<String?>(
      key: const Key('kds-table-filter'),
      width: 190,
      initialSelection: c.tableFilter,
      label: const Text('Bàn / khu'),
      dropdownMenuEntries: [
        const DropdownMenuEntry(value: null, label: 'Tất cả'),
        for (final table in c.tables)
          DropdownMenuEntry(
            value: table,
            label: table.isEmpty ? 'Mang về' : 'Bàn $table',
          ),
      ],
      onSelected: c.filterTable,
    );
    final search = SizedBox(
      width: 220,
      child: TextField(
        key: const Key('kds-search'),
        onChanged: c.setSearch,
        decoration: const InputDecoration(
          isDense: true,
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.search),
          hintText: 'Tìm mã đơn, bàn…',
        ),
      ),
    );
    final live = RealtimeChip(coordinator: realtime);
    final refresh = IconButton.outlined(
      key: const Key('kds-refresh'),
      tooltip: 'Tải lại phiếu',
      onPressed: c.loading || c.busy ? null : c.load,
      icon: c.loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh),
    );
    final days = [
      DayMenuButton<KdsDay>(
        key: const Key('kds-day'),
        values: KdsDay.values,
        selected: c.day,
        highlight: c.day != KdsDay.today,
        buttonLabel: c.day == KdsDay.picked && c.pickedDate != null
            ? '${c.pickedDate!.day.toString().padLeft(2, '0')}/${c.pickedDate!.month.toString().padLeft(2, '0')}'
            : c.day.label,
        itemLabel: (d) => d == KdsDay.all || d == KdsDay.picked
            ? d.label
            : '${d.label} (${c.countDay(d)})',
        onSelected: (d) =>
            d == KdsDay.picked ? _pickKdsDate(context, c) : c.setDay(d),
      ),
    ];
    final chips = [
      for (final q in KdsQuick.values)
        ChoiceChip(
          key: Key('kds-quick-${q.name}'),
          selected: c.quick == q,
          showCheckmark: false,
          selectedColor: AppColors.primaryContainer,
          backgroundColor: AppColors.surfaceContainerLowest,
          labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: c.quick == q ? Colors.white : AppColors.onSurface,
          ),
          onSelected: (_) => c.setQuick(q),
          label: Text('${q.label} (${c.countQuick(q)})'),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // A narrow window keeps its room for the tickets: everything sits on one line that scrolls sideways.
      child: size == DesktopSize.compact
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final w in [
                    title,
                    tables,
                    search,
                    ...days,
                    ...chips,
                    live,
                    refresh,
                  ])
                    Padding(padding: const EdgeInsets.only(right: 8), child: w),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [title, tables, search, live, refresh],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [...days, const SizedBox(width: 12), ...chips],
                ),
              ],
            ),
    );
  }
}

class _Wide extends StatelessWidget {
  const _Wide({required this.controller});
  final DesktopKdsController controller;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final column in KdsColumn.values)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _Column(controller: controller, column: column),
          ),
        ),
      SizedBox(
        width: 380,
        child: DesktopPanel(child: KdsTicketDetail(controller: controller)),
      ),
    ],
  );
}

class _Medium extends StatelessWidget {
  const _Medium({required this.controller});
  final DesktopKdsController controller;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _ColumnTabs(controller: controller),
      const SizedBox(height: 8),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Column(
                controller: controller,
                column: controller.column,
                header: false,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 340,
              child: DesktopPanel(
                child: KdsTicketDetail(controller: controller),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Compact extends StatelessWidget {
  const _Compact({required this.controller});
  final DesktopKdsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.selected != null) {
      return DesktopPanel(
        child: KdsTicketDetail(
          controller: controller,
          onBack: () => controller.select(null),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ColumnTabs(controller: controller),
        const SizedBox(height: 8),
        Expanded(
          child: _Column(
            controller: controller,
            column: controller.column,
            header: false,
          ),
        ),
      ],
    );
  }
}

class _ColumnTabs extends StatelessWidget {
  const _ColumnTabs({required this.controller});
  final DesktopKdsController controller;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final column in KdsColumn.values)
        ChoiceChip(
          key: Key('kds-tab-${column.name}'),
          selected: controller.column == column,
          onSelected: (_) => controller.showColumn(column),
          label: Text('${column.label} (${controller.count(column)})'),
        ),
    ],
  );
}

class _Column extends StatelessWidget {
  const _Column({
    required this.controller,
    required this.column,
    this.header = true,
  });
  final DesktopKdsController controller;
  final KdsColumn column;
  final bool header;

  @override
  Widget build(BuildContext context) {
    final tickets = controller.inColumn(column);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    column.label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                DesktopChip('${tickets.length}'),
              ],
            ),
          ),
        Expanded(
          child: tickets.isEmpty
              ? DesktopMessageView(
                  icon: Icons.inbox_outlined,
                  title: 'Không có phiếu',
                  message: controller.tableFilter == null
                      ? null
                      : 'Đang lọc theo một bàn. Chọn Tất cả để xem hết.',
                )
              : Scrollbar(
                  child: ListView(
                    children: [
                      for (final KdsTicket t in tickets)
                        KdsTicketTile(
                          key: Key('kds-ticket-${t.ticket.code}'),
                          ticket: t,
                          selected: controller.selectedId == t.id,
                          onSelect: () => controller.select(t.id),
                          movedFrom: controller.tableChangeOf(t.id)?.from,
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// "Phiếu hủy": an order that was in the queue has been cancelled, so it is not made. The Bar only agrees to a cancellation while the ticket
/// is still waiting (not accepted, nothing brewed or printed), so a drink already started is never in this case.
/// It stays until the barista says they have seen it, so the ticket does not just disappear.
class _CancelSlip extends StatelessWidget {
  const _CancelSlip({required this.slip, required this.onSeen});
  final KdsCancelSlip slip;
  final VoidCallback onSeen;

  @override
  Widget build(BuildContext context) {
    final at = slip.at;
    final time =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return Container(
      key: Key('kds-cancel-${slip.code}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error),
      ),
      child: Row(
        children: [
          const Icon(Icons.cancel_outlined, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Phiếu hủy · Đơn ${slip.code} (${slip.location}) đã bị hủy ($time). Không pha đơn này nữa.',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.onErrorContainer,
              ),
            ),
          ),
          TextButton(
            key: Key('kds-cancel-seen-${slip.code}'),
            onPressed: onSeen,
            child: const Text('Đã biết'),
          ),
        ],
      ),
    );
  }
}

/// "Món bị hủy": some drinks of an order still in the queue were cancelled, so the ticket is smaller. It stays until the barista says they
/// have seen it, so the drinks taken off are not made.
class _LineCancelSlip extends StatelessWidget {
  const _LineCancelSlip({required this.slip, required this.onSeen});
  final KdsLineCancelSlip slip;
  final VoidCallback onSeen;

  @override
  Widget build(BuildContext context) {
    final at = slip.at;
    final time =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return Container(
      key: Key('kds-line-cancel-${slip.code}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error),
      ),
      child: Row(
        children: [
          const Icon(Icons.remove_circle_outline, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Món bị hủy · Đơn ${slip.code} (${slip.location}) bỏ ${slip.text} ($time). Không pha các món này.',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.onErrorContainer,
              ),
            ),
          ),
          TextButton(
            key: Key('kds-line-cancel-seen-${slip.code}'),
            onPressed: onSeen,
            child: const Text('Đã biết'),
          ),
        ],
      ),
    );
  }
}

/// "Phiếu đổi bàn": the cashier moved the session of an order that is still in the queue, so the drink goes to the new table. Nothing has
/// to be accepted; it stays until the barista says they have seen it, so the move is not missed.
class _TableChangeSlip extends StatelessWidget {
  const _TableChangeSlip({required this.change, required this.onSeen});
  final KdsTableChange change;
  final VoidCallback onSeen;

  @override
  Widget build(BuildContext context) {
    final at = change.at;
    final time =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return Container(
      key: Key('kds-table-change-${change.code}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.tertiaryFixed,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.tertiary),
      ),
      child: Row(
        children: [
          const Icon(Icons.swap_horiz, color: AppColors.tertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Phiếu đổi bàn · Đơn ${change.code}: bàn ${change.from} → bàn ${change.to} ($time). Mang ly đến bàn mới.',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            key: Key('kds-table-change-seen-${change.code}'),
            onPressed: onSeen,
            child: const Text('Đã biết'),
          ),
        ],
      ),
    );
  }
}

/// Opens the calendar to pick the one day of tickets to look at; closing it without a choice leaves the board as it was.
Future<void> _pickKdsDate(BuildContext context, DesktopKdsController c) async {
  final now = DateTime.now();
  final picked = await showDatePicker(
    context: context,
    initialDate: c.pickedDate ?? now,
    firstDate: DateTime(now.year - 2),
    lastDate: now,
    helpText: 'Chọn ngày xem phiếu',
    cancelText: 'Hủy',
    confirmText: 'Chọn',
  );
  if (picked != null) c.pickDate(picked);
}
