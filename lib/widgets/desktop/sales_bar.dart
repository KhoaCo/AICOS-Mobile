import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'order_flow.dart';

/// A thin vertical rule between the facts of the session.
class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 16, color: AppColors.outlineVariant);
}

/// Title of the sales page, with the reminder of where payment happens and (when the page has its own header) the shift, refresh and
/// notification controls at the right. [tight] (a short window) keeps only the title and the controls.
class SalesHeader extends StatelessWidget {
  const SalesHeader({
    required this.wide,
    this.trailing,
    this.tight = false,
    super.key,
  });
  final bool wide;
  final Widget? trailing;
  final bool tight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
    child: Row(
      children: [
        const Icon(Icons.shopping_cart_outlined, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bán hàng',
                key: Key('sales-title'),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              if (!tight)
                const Text(
                  'Tạo đơn mới hoặc gọi thêm món cho phiên bàn',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
            ],
          ),
        ),
        if (wide && !tight)
          Container(
            constraints: const BoxConstraints(maxWidth: 380),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline, size: 20),
                SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Lưu ý: thanh toán thực hiện ở Sơ đồ bàn (chi tiết bàn) khi khách báo thanh toán.',
                    key: Key('sales-note'),
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    ),
  );
}

/// The table of the order: a selector with the state of its session, and the three ways to start (a new order on an empty table, more
/// drinks on a running session, a takeaway order). The first two follow from the table; the third is a choice.
class SalesTableBar extends StatelessWidget {
  const SalesTableBar({
    required this.controller,
    this.compact = false,
    super.key,
  });
  final DesktopCashierController controller;

  /// A short window (or large text): only the table, its state and the takeaway switch, without the three tiles.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final order = c.order;
    final table = order.table;
    final session = table == null ? null : c.sessionOf(table);
    final takeaway = order.takeaway;
    final orderable = [
      for (final t in c.tables)
        if (t.canOrder) t,
    ];
    final minutes = session == null
        ? null
        : DateTime.now().difference(session.openedAt).inMinutes;

    final chip = takeaway
        ? DesktopChip(
            order.counter ? 'Tại quầy' : 'Mang về',
            color: AppColors.secondaryContainer,
            onColor: AppColors.onSecondaryContainer,
          )
        : table == null
        ? const DesktopChip('Chưa chọn bàn')
        : session != null && session.hasNoOrders
        ? const DesktopChip('Phiên không còn đơn')
        : session != null
        ? const DesktopChip(
            'Phiên đang mở',
            color: AppColors.tertiaryFixed,
            onColor: AppColors.tertiary,
          )
        : const DesktopChip('Bàn trống: sẽ mở phiên mới');

    return Container(
      margin: EdgeInsets.fromLTRB(16, 0, 16, compact ? 6 : 8),
      padding: EdgeInsets.all(compact ? 8 : 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 180, maxWidth: 240),
                // Rebuilt when the table changes from outside (the field only reads its initial value).
                child: KeyedSubtree(
                  key: ValueKey('${table?.id}/$takeaway'),
                  child: DropdownButtonFormField<String>(
                    key: const Key('sales-table'),
                    isExpanded: true,
                    initialValue: takeaway ? null : table?.id,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Bàn',
                      border: OutlineInputBorder(),
                    ),
                    hint: Text(
                      takeaway
                          ? (order.counter ? 'Tại quầy' : 'Mang về')
                          : 'Chọn bàn',
                    ),
                    items: [
                      for (final t in orderable)
                        DropdownMenuItem(
                          value: t.id,
                          child: Text(
                            !c.hasGuests(t)
                                ? t.code
                                : '${t.code} · đang có khách',
                          ),
                        ),
                    ],
                    onChanged: order.locked
                        ? null
                        : (id) {
                            final picked = orderable
                                .where((t) => t.id == id)
                                .firstOrNull;
                            if (picked != null) {
                              startOrderFlow(context, c, picked);
                            }
                          },
                  ),
                ),
              ),
              chip,
              if (session != null) ...[
                Text(
                  'Phiên: #${shortId(session.id)}',
                  key: const Key('sales-session'),
                  style: const TextStyle(fontSize: 13),
                ),
                const _Divider(),
                Text(
                  'Mở lúc: ${mainTime(session.openedAt)}',
                  style: const TextStyle(fontSize: 13),
                ),
                const _Divider(),
                Text(
                  'Thời gian: $minutes phút',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ],
          ),
          if (compact)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('sales-mode-takeaway'),
                onPressed: takeaway
                    ? null
                    : () => startTakeawayFlow(context, c),
                icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                label: Text(
                  takeaway
                      ? (order.counter
                            ? 'Đang tạo đơn tại quầy'
                            : 'Đang tạo đơn mang về')
                      : 'Đơn mang về',
                ),
              ),
            ),
        ],
      ),
    );
  }
}
