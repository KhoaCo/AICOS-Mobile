import 'package:flutter/material.dart';

import '../../desktop/desktop_pos_controller.dart';
import '../../models/order_creation_models.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../create_order/guest_count_selector.dart';
import '../table_detail/order_item_tile.dart' show OrderItemImage;
import 'desktop_state_views.dart';

/// Cart and bill of the selected table. The total and the two actions sit in a footer that never scrolls away, so a short window keeps
/// them visible. Sending and paying both ask for a confirmation, and a second click while one is running does nothing.
class PosCartPanel extends StatelessWidget {
  const PosCartPanel({required this.controller, this.onPickTable, super.key});

  final DesktopPosController controller;

  /// Shown when the table list is not on screen (medium and narrow windows).
  final VoidCallback? onPickTable;

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
    String action,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      controller,
      controller.menu,
      controller.tables,
    ]),
    builder: (context, _) {
      final c = controller;
      final table = c.table;
      final cart = c.menu.cart;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    table == null ? 'Chưa chọn bàn' : 'Bàn ${table.code}',
                    key: const Key('pos-cart-title'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (onPickTable != null)
                  OutlinedButton(
                    key: const Key('pos-pick-table'),
                    onPressed: onPickTable,
                    child: Text(table == null ? 'Chọn bàn' : 'Đổi bàn'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Scrollbar(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                children: [
                  if (c.problem != null)
                    DesktopBanner(
                      message: c.problem!,
                      isError: true,
                      onClose: c.dismissMessages,
                    ),
                  if (c.notice != null)
                    DesktopBanner(
                      message: c.notice!,
                      onClose: c.dismissMessages,
                    ),
                  if (table == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Chọn bàn để bắt đầu gọi món.',
                        style: TextStyle(color: AppColors.onSurfaceVariant),
                      ),
                    )
                  else ...[
                    if (table.status == TableStatus.cleaning)
                      const DesktopBanner(
                        message:
                            'Bàn đang chờ dọn. Chọn bàn khác hoặc dọn bàn trước khi gọi món.',
                        isError: true,
                      ),
                    if (table.status == TableStatus.vacant)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const Expanded(child: Text('Số khách')),
                            GuestCountSelector(
                              value: c.guests,
                              onChanged: c.setGuests,
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (cart.isEmpty && table != null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Giỏ trống. Chọn món ở Menu.',
                        style: TextStyle(color: AppColors.onSurfaceVariant),
                      ),
                    ),
                  for (final item in cart)
                    PosCartLine(
                      item: item,
                      onMinus: () => c.menu.changeQuantity(item.id, -1),
                      onPlus: () => c.menu.changeQuantity(item.id, 1),
                      onRemove: () => c.menu.removeItem(item.id),
                    ),
                  if (table != null && table.orders.isNotEmpty) ...[
                    const Divider(height: 24),
                    const Text(
                      'Đã gọi',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    for (final order in table.orders)
                      _PlacedOrder(order: order),
                  ],
                ],
              ),
            ),
          ),
          _Footer(
            controller: c,
            onSend: () async {
              final t = c.table;
              if (t == null || !c.canOrder) return;
              final ok = await _confirm(
                context,
                'Gửi đơn đến Bar?',
                '${c.menu.totalQuantity} món cho bàn ${t.code}, tổng ${formatVnd(c.menu.totalPrice)}.',
                'Gửi đơn',
              );
              if (ok) await c.submit();
            },
            onPay: () async {
              final t = c.table;
              if (t == null || !c.canPay) return;
              final ok = await _confirm(
                context,
                'Xác nhận thu tiền mặt?',
                'Đã nhận ${formatVnd(t.unpaidAmount)} tiền mặt cho bàn ${t.code}. Đây là Demo, không thu tiền thật.',
                'Đã nhận tiền',
              );
              if (ok) await c.payCash();
            },
          ),
        ],
      );
    },
  );
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.controller,
    required this.onSend,
    required this.onPay,
  });
  final DesktopPosController controller;
  final VoidCallback onSend;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final unpaid = c.table?.unpaidAmount ?? 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainerLow,
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Giỏ hiện tại')),
              Text(
                formatVnd(c.menu.totalPrice),
                key: const Key('pos-cart-total'),
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (c.table != null)
            Row(
              children: [
                const Expanded(child: Text('Chưa thanh toán của bàn')),
                Text(
                  formatVnd(unpaid),
                  key: const Key('pos-unpaid-total'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              OutlinedButton.icon(
                key: const Key('pos-pay-cash'),
                onPressed: c.canPay ? onPay : null,
                icon: c.paying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.payments_outlined),
                label: const Text('Thu tiền mặt'),
              ),
              FilledButton.icon(
                key: const Key('pos-send-order'),
                onPressed: c.canOrder ? onSend : null,
                icon: c.submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_outlined),
                label: const Text('Gửi đơn đến Bar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One line of a cart with its quantity controls. Shared by the Demo and the server order; [locked] switches the controls off.
class PosCartLine extends StatelessWidget {
  const PosCartLine({
    required this.item,
    required this.onMinus,
    required this.onPlus,
    required this.onRemove,
    this.onEdit,
    this.locked = false,
    super.key,
  });
  final CartItem item;
  final VoidCallback onMinus, onPlus, onRemove;

  /// Change the options of the line (the pencil); not offered when null.
  final VoidCallback? onEdit;
  final bool locked;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OrderItemImage(url: item.product.imageUrl),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.product.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (item.optionLabels.isNotEmpty)
                Text(
                  item.optionLabels.join(' · '),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              if (item.note.trim().isNotEmpty)
                Text(
                  item.note.trim(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.outline,
                  ),
                ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton.outlined(
                    tooltip: 'Giảm số lượng',
                    visualDensity: VisualDensity.compact,
                    onPressed: locked ? null : onMinus,
                    icon: const Icon(Icons.remove, size: 16),
                  ),
                  Text(
                    '${item.quantity}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  IconButton.outlined(
                    tooltip: 'Tăng số lượng',
                    visualDensity: VisualDensity.compact,
                    onPressed: locked ? null : onPlus,
                    icon: const Icon(Icons.add, size: 16),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatVnd(item.totalPrice),
              style: const TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontWeight: FontWeight.w800,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onEdit != null)
                  IconButton(
                    tooltip: 'Sửa tùy chọn món',
                    visualDensity: VisualDensity.compact,
                    onPressed: locked ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                IconButton(
                  tooltip: 'Bỏ khỏi giỏ',
                  visualDensity: VisualDensity.compact,
                  onPressed: locked ? null : onRemove,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppColors.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

class _PlacedOrder extends StatelessWidget {
  const _PlacedOrder({required this.order});
  final TableOrderRound order;

  @override
  Widget build(BuildContext context) {
    final paid = order.isPaymentLocked;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${order.code} · ${order.itemCount} món',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          DesktopChip(
            paid ? 'Đã thanh toán' : order.barStatus.label,
            color: paid ? AppColors.tertiaryFixed : null,
            onColor: paid ? AppColors.tertiary : null,
          ),
          const SizedBox(width: 8),
          Text(
            formatVnd(order.amount),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
