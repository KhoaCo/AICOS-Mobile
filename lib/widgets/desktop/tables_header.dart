import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/cashier_dashboard_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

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
    final cards = <_Kpi>[
      _Kpi(
        dense: dense,
        valueKey: 'tables-kpi-open',
        icon: Icons.table_restaurant_outlined,
        label: 'Bàn đang mở',
        value: '${c.openTableCount} / ${c.serviceTableCount}',
        note: 'bàn có khách / bàn nhận đơn',
      ),
      _Kpi(
        dense: dense,
        valueKey: 'tables-kpi-transactions',
        icon: Icons.receipt_long_outlined,
        label: 'Giao dịch hôm nay',
        value: figure((d) => '${d.count}'),
        note: c.dashboard.collectionsError ?? 'đã xác nhận',
      ),
      _Kpi(
        dense: dense,
        valueKey: 'tables-kpi-collected',
        icon: Icons.payments_outlined,
        label: 'Thu đã xác nhận',
        value: figure((d) => formatVnd(d.total)),
        note: 'không phải doanh thu thuần',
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
              for (final card in cards) ...[
                Expanded(child: card),
                const SizedBox(width: 10),
              ],
              ?trailing,
            ],
          );
        }
        final columns = box.maxWidth >= 640
            ? 3
            : box.maxWidth >= 420
            ? 2
            : 1;
        final width = (box.maxWidth - 10 * (columns - 1)) / columns;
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
              Wrap(spacing: 8, runSpacing: 6, children: cards)
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final card in cards) SizedBox(width: width, child: card),
                ],
              ),
          ],
        );
      },
    );
  }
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

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.valueKey,
    required this.icon,
    required this.label,
    required this.value,
    required this.note,
    required this.dense,
  });
  final String valueKey, label, value, note;
  final bool dense;
  final IconData icon;

  @override
  Widget build(BuildContext context) => dense ? _compact() : _card();

  Widget _compact() => DecoratedBox(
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

  Widget _card() => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryFixed.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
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
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    key: Key(valueKey),
                    style: const TextStyle(
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  note,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.outline,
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
