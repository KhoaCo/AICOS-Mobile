import 'package:flutter/material.dart';

import '../../desktop/desktop_kds_history_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../desktop/kds_source.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'toolbar_card.dart';

/// The history page of the Barista workspace: a card to search and narrow the finished tickets, the list and, beside it (or instead of it in a
/// narrow window), the chosen ticket with its lines and times.
class KdsHistoryView extends StatelessWidget {
  const KdsHistoryView({required this.controller, super.key});
  final DesktopKdsHistoryController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (!c.loaded && c.error == null) {
      return const DesktopMessageView(
        icon: Icons.hourglass_empty,
        title: 'Đang tải lịch sử phiếu…',
        busy: true,
      );
    }
    if (c.error != null && !c.loaded) {
      return DesktopMessageView(
        icon: Icons.cloud_off_outlined,
        title: 'Chưa tải được lịch sử phiếu',
        message: c.error,
        actionLabel: 'Thử lại',
        onAction: c.load,
      );
    }
    final size = DesktopSize.of(context);
    final compact = size == DesktopSize.compact;
    final list = DesktopPanel(child: _TicketList(controller: c));
    final detail = DesktopPanel(
      child: _TicketDetail(
        controller: c,
        onBack: compact ? () => c.select(null) : null,
      ),
    );
    if (compact && c.selectedId != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: detail,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: DesktopBanner(
              message: c.error!,
              isError: true,
              actionLabel: 'Thử lại',
              onAction: c.loading ? null : c.load,
            ),
          ),
        _Toolbar(controller: c),
        Expanded(
          child: compact
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: list,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                        child: list,
                      ),
                    ),
                    SizedBox(
                      width: size == DesktopSize.wide ? 420 : 340,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
                        child: detail,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Toolbar extends StatefulWidget {
  const _Toolbar({required this.controller});
  final DesktopKdsHistoryController controller;

  @override
  State<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<_Toolbar> {
  // The search keeps its own text controller so typing is not interrupted by rebuilds.
  late final TextEditingController _text = TextEditingController(
    text: widget.controller.search,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ToolbarCard(
      search: TextField(
        key: const Key('history-search'),
        controller: _text,
        onChanged: c.setSearch,
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.search),
          hintText: 'Tìm mã đơn, bàn…',
          suffixIcon: c.search.isEmpty
              ? null
              : IconButton(
                  key: const Key('history-search-clear'),
                  tooltip: 'Xóa tìm kiếm',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _text.clear();
                    c.setSearch('');
                  },
                ),
        ),
      ),
      actions: [
        _DayMenu(controller: c),
        IconButton(
          key: const Key('history-refresh'),
          tooltip: 'Tải lại lịch sử',
          onPressed: c.loading ? null : c.load,
          icon: const Icon(Icons.refresh),
        ),
      ],
      chips: [
        for (final s in KdsHistoryScope.values)
          ChoiceChip(
            key: Key('history-scope-${s.name}'),
            selected: c.scope == s,
            showCheckmark: false,
            selectedColor: AppColors.primaryContainer,
            backgroundColor: AppColors.surfaceContainerLowest,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w700,
              color: c.scope == s ? Colors.white : AppColors.onSurface,
            ),
            onSelected: (_) => c.setScope(s),
            label: Text('${s.label} (${c.count(s)})'),
          ),
      ],
    );
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// The day shown, as a button that opens the choices (every day, today, yesterday, a week, or a day picked in the calendar).
class _DayMenu extends StatelessWidget {
  const _DayMenu({required this.controller});
  final DesktopKdsHistoryController controller;

  String _name(KdsHistoryDay d) =>
      d == KdsHistoryDay.picked && controller.pickedDate != null
      ? '${_two(controller.pickedDate!.day)}/${_two(controller.pickedDate!.month)}'
      : d.label;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return PopupMenuButton<KdsHistoryDay>(
      key: const Key('history-day'),
      tooltip: 'Chọn ngày xem phiếu',
      onSelected: (d) =>
          d == KdsHistoryDay.picked ? _pickDate(context, c) : c.setDay(d),
      itemBuilder: (_) => [
        for (final d in KdsHistoryDay.values)
          PopupMenuItem(
            key: Key('history-day-${d.name}'),
            value: d,
            child: Text(
              d == KdsHistoryDay.all || d == KdsHistoryDay.picked
                  ? d.label
                  : '${d.label} (${c.countDay(d)})',
              style: TextStyle(
                fontWeight: c.day == d ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.day == KdsHistoryDay.all
              ? AppColors.surfaceContainerLowest
              : AppColors.secondaryContainer,
          border: Border.all(color: AppColors.primary),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: AppColors.primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Ngày: ${_name(c.day)}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }
}

/// Opens the calendar to pick the one day to look at; closing it without a choice leaves the list as it was.
Future<void> _pickDate(
  BuildContext context,
  DesktopKdsHistoryController c,
) async {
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

/// "05/12 10:25" in the local zone, or "—" when the Backend did not say.
String _stamp(DateTime? t) =>
    t == null ? '—' : '${_two(t.day)}/${_two(t.month)} ${hourMinute(t)}';

DateTime? _time(Object? iso) => DateTime.tryParse('$iso')?.toLocal();

/// How long the ticket took from its creation to ready, as "8 phút", or null when it never got ready.
String? _took(KdsTicket t) {
  final created = t.createdAt, ready = _time(t.ticket.data['readyAtUtc']);
  if (created == null || ready == null) return null;
  final minutes = ready.difference(created).inMinutes;
  return minutes < 1 ? 'dưới 1 phút' : '$minutes phút';
}

(Color, Color) _statusColors(String status) => switch (status) {
  'Cancelled' => (const Color(0xFFFFDAD6), const Color(0xFF93000A)),
  'Completed' ||
  'ReadyForPickup' => (AppColors.tertiaryFixed, AppColors.tertiary),
  _ => (AppColors.surfaceContainerHigh, AppColors.onSurfaceVariant),
};

class _TicketList extends StatelessWidget {
  const _TicketList({required this.controller});
  final DesktopKdsHistoryController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final rows = c.shown;
    if (rows.isEmpty) {
      return DesktopMessageView(
        icon: Icons.history,
        title: 'Không có phiếu nào',
        message: c.tickets.isEmpty
            ? 'Chưa có phiếu nào đã làm xong.'
            : 'Không có phiếu nào ở mục này. Thử chọn Cả quầy hoặc xóa từ khóa tìm.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(8),
      itemCount: rows.length + (c.hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, i) {
        if (i == rows.length) {
          return Center(
            child: TextButton(
              key: const Key('history-more'),
              onPressed: c.loading ? null : c.loadMore,
              child: const Text('Tải thêm phiếu cũ hơn'),
            ),
          );
        }
        return _TicketRow(
          ticket: rows[i],
          selected: rows[i].id == c.selectedId,
          onTap: () => c.select(rows[i].id),
        );
      },
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({
    required this.ticket,
    required this.selected,
    required this.onTap,
  });
  final KdsTicket ticket;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = ticket.ticket;
    final (background, foreground) = _statusColors(t.status);
    final by = t.acceptance?['acceptedName'];
    final took = _took(ticket);
    return Material(
      color: selected ? AppColors.primaryFixed : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('history-ticket-${t.code}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t.code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  DesktopChip(
                    t.status == 'Cancelled' ? 'Đã hủy' : t.label,
                    color: background,
                    onColor: foreground,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${t.location} • ${ticket.cups} ly'
                '${by == null ? '' : ' • $by'}',
                style: const TextStyle(color: AppColors.onSurfaceVariant),
              ),
              Text(
                'Tạo ${_stamp(ticket.createdAt)}'
                '${took == null ? '' : ' • làm xong sau $took'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketDetail extends StatelessWidget {
  const _TicketDetail({required this.controller, this.onBack});
  final DesktopKdsHistoryController controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ticket = c.selected;
    if (ticket == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một phiếu',
        message: 'Các món, ghi chú và giờ làm hiện ở đây.',
      );
    }
    final t = ticket.ticket;
    final accepted = t.acceptance;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            if (onBack != null)
              IconButton(
                key: const Key('history-back'),
                tooltip: 'Danh sách phiếu',
                visualDensity: VisualDensity.compact,
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back),
              ),
            Expanded(
              child: Text(
                t.code,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            DesktopChip(t.status == 'Cancelled' ? 'Đã hủy' : t.label),
          ],
        ),
        const SizedBox(height: 12),
        _Fact(
          'Nơi nhận',
          '${t.location}${ticket.area == null ? '' : ' • ${ticket.area}'}',
        ),
        _Fact('Số ly', '${ticket.cups}'),
        if (t.cycle > 0) _Fact('Làm lại', '${t.cycle} lần'),
        _Fact('Tạo lúc', _stamp(ticket.createdAt)),
        _Fact('Bắt đầu pha', _stamp(_time(t.data['brewingStartedAtUtc']))),
        _Fact('Sẵn sàng lúc', _stamp(_time(t.data['readyAtUtc']))),
        if (accepted != null)
          _Fact('Người nhận', '${accepted['acceptedName'] ?? '—'}'),
        const Divider(height: 28),
        const Text('Các món', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        if (c.detailLoading)
          const Center(child: CircularProgressIndicator())
        else if (c.detailError != null)
          Text(
            c.detailError!,
            key: const Key('history-detail-error'),
            style: const TextStyle(color: AppColors.error),
          )
        else if (ticket.items.isEmpty)
          const Text('Phiếu này không có món nào được ghi lại.')
        else
          for (final item in ticket.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item['quantity']}×',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${item['productName'] ?? ''}'),
                        if ('${item['note'] ?? ''}'.trim().isNotEmpty)
                          Text(
                            'Ghi chú: ${item['note']}',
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
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
