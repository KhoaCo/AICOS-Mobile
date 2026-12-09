import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/cashier_dashboard_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'kpi_card.dart';

/// The top of Sơ đồ bàn, across the whole page: the title with the branch, three figures and (in a window with a sidebar) the shift,
/// connection, refresh and bell controls that the other sections show in their own header. The tables come from the table list; the
/// transactions and the money come from the Backend's confirmed collections of today (the same read as the home screen), which are
/// collections, not net sales.
class TablesHeader extends StatelessWidget {
  const TablesHeader({
    required this.controller,
    this.branchName,
    this.trailing,
    super.key,
  });
  final DesktopCashierController controller;
  final String? branchName;

  /// The shift chip, live-connection chip, refresh and bell (null when the narrow layout shows them above the page).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final collections = c.dashboard.collections;
    final waiting = collections == null && c.dashboard.collectionsError == null;
    String figure(String Function(CashierCollections) show) =>
        collections == null ? (waiting ? '…' : '—') : show(collections);
    // A short window (or large text) gets one compact line instead of three cards, so the tables stay in reach.
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final dense =
        MediaQuery.sizeOf(context).height < 700 * (scale < 1 ? 1 : scale);
    // The same card as Báo cáo and Ca thu ngân, in its compact size so the header is no taller than before (the table detail keeps its
    // pinned buttons only while it has 560px of height).
    List<Widget> cards() => [
      if (dense) ...[
        for (final k in _figures(c, figure))
          _Pill(
            valueKey: k.valueKey,
            icon: k.icon,
            label: k.label,
            value: k.value,
          ),
      ] else
        for (final k in _figures(c, figure))
          KpiCard(
            valueKey: k.valueKey,
            icon: k.icon,
            label: k.label,
            value: k.value,
            lines: [k.note],
            compact: true,
          ),
    ];
    final title = _Title(branchName: branchName);
    return LayoutBuilder(
      builder: (context, box) {
        // Title, three cards and the controls on one line when the page is wide enough for all of them.
        final oneLine = !dense && box.maxWidth >= 1080;
        if (oneLine) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(width: 230, child: title),
              const SizedBox(width: 12),
              Expanded(child: KpiWrap(cards: cards(), rowFrom: 0, pairFrom: 0)),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: title),
                ?trailing,
              ],
            ),
            const SizedBox(height: 8),
            if (dense)
              Wrap(spacing: 8, runSpacing: 6, children: cards())
            else
              KpiWrap(cards: cards(), rowFrom: 640, pairFrom: 420),
          ],
        );
      },
    );
  }

  static List<_Figure> _figures(
    DesktopCashierController c,
    String Function(String Function(CashierCollections)) figure,
  ) => [
    _Figure(
      'tables-kpi-open',
      Icons.table_restaurant_outlined,
      'Bàn đang mở',
      '${c.openTableCount} / ${c.serviceTableCount}',
      'bàn có khách / bàn nhận đơn',
    ),
    _Figure(
      'tables-kpi-transactions',
      Icons.receipt_long_outlined,
      'Giao dịch hôm nay',
      figure((d) => '${d.count}'),
      c.dashboard.collectionsError ?? 'đã xác nhận',
    ),
    _Figure(
      'tables-kpi-collected',
      Icons.payments_outlined,
      'Thu đã xác nhận',
      figure((d) => formatVnd(d.total)),
      'không phải doanh thu thuần',
    ),
  ];
}

class _Figure {
  const _Figure(this.valueKey, this.icon, this.label, this.value, this.note);
  final String valueKey, label, value, note;
  final IconData icon;
}

class _Title extends StatelessWidget {
  const _Title({required this.branchName});
  final String? branchName;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.map_outlined, size: 30, color: AppColors.primary),
      const SizedBox(width: 10),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Sơ đồ bàn',
              key: Key('tables-title'),
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            if (branchName != null && branchName!.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 16,
                    color: AppColors.primaryContainer,
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      branchName!,
                      key: const Key('tables-branch'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}

/// The one-line form of a figure for a short window: icon, what it is and the value in a small pill.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.valueKey,
    required this.icon,
    required this.label,
    required this.value,
  });
  final String valueKey, label, value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            key: Key(valueKey),
            style: const TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}
