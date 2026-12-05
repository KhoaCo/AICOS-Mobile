import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../controllers/customer/customer_order_controller.dart';
import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'customer_product_flow.dart';
import 'product_thumb.dart';
import 'voucher_picker.dart';
import '../../utils/telex_input_formatter.dart';

/// Cart for the current table session: edit/remove lines, add an order note, then "Đặt món (tổng)". Used as a bottom
/// sheet on phones and as a side pane on wide screens; [onSubmitted] runs after a successful submit (the caller shows
/// the success page). Retry and double taps reuse the same operation key, so they never create two orders.
class CustomerCartPanel extends StatelessWidget {
  const CustomerCartPanel({required this.hub, this.onSubmitted, super.key});
  final CustomerHub hub;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => _CartRefresher(
    hub: hub,
    child: ListenableBuilder(
      listenable: Listenable.merge([hub.orders, hub.context]),
      builder: (context, _) {
        final orders = hub.orders;
        final session = hub.context.session;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.surfaceContainerHighest),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      orders.sharedMode ? 'Giỏ hàng của bàn' : 'Giỏ hàng',
                      key: const ValueKey('cart-title'),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (session != null)
                      Chip(
                        avatar: const Icon(Icons.table_restaurant, size: 16),
                        label: Text('Bàn ${session.tableCode}'),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (orders.sharedMode)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Mọi người ngồi cùng bàn đều thấy và sửa được giỏ này.',
                      key: ValueKey('cart-shared-hint'),
                      style: TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (orders.cartNotice != null)
                  Container(
                    key: const ValueKey('cart-notice'),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            orders.cartNotice!,
                            style: const TextStyle(fontSize: 12, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (orders.cart.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      'Giỏ hàng đang trống. Chọn món ở tab Menu để thêm vào đây.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.outline, height: 1.4),
                    ),
                  )
                else
                  for (final item in orders.cart)
                    _CartLine(hub: hub, item: item),
                if (orders.cart.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  const Text(
                    'Ghi chú cho đơn hàng',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _OrderNote(hub: hub),
                  const Divider(height: 22),
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'Tạm tính',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Real prices are larger than the Demo ones: at large text on a narrow phone the total shrinks instead of overflowing.
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatVnd(orders.cartTotal),
                              key: const ValueKey('cart-total'),
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  VoucherCartRow(
                    hub: hub,
                    amount: orders.cartTotal,
                    branchId: hub.context.branch?.id,
                    code: orders.promotionCode,
                    discount: orders.promotionDiscount,
                    enabled: orders.cartEditable,
                    onChanged: (code, discount) =>
                        orders.setPromotion(code, discount: discount),
                  ),
                  _SubmitArea(hub: hub, onSubmitted: onSubmitted),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Keeps the cart of the table fresh while it is on screen: other phones at the table may change it. Demo has a private cart: nothing to do.
class _CartRefresher extends StatefulWidget {
  const _CartRefresher({required this.hub, required this.child});
  final CustomerHub hub;
  final Widget child;

  @override
  State<_CartRefresher> createState() => _CartRefresherState();
}

class _CartRefresherState extends State<_CartRefresher> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final orders = widget.hub.orders;
    if (!orders.sharedMode) return;
    orders.refreshCart();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (orders.sharedMode && orders.cartEditable) orders.refreshCart();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _OrderNote extends StatefulWidget {
  const _OrderNote({required this.hub});
  final CustomerHub hub;

  @override
  State<_OrderNote> createState() => _OrderNoteState();
}

class _OrderNoteState extends State<_OrderNote> {
  late final _controller = TextEditingController(
    text: widget.hub.orders.orderNote,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    key: const ValueKey('cart-note'),
    inputFormatters: const [TelexInputFormatter()],
    controller: _controller,
    enabled: widget.hub.orders.cartEditable,
    onChanged: widget.hub.orders.setOrderNote,
    textInputAction: TextInputAction.done,
    decoration: InputDecoration(
      hintText: 'Ví dụ: không dùng ống hút…',
      isDense: true,
      filled: true,
      fillColor: AppColors.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.outlineVariant),
      ),
    ),
  );
}

class _CartLine extends StatelessWidget {
  const _CartLine({required this.hub, required this.item});
  final CustomerHub hub;
  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final orders = hub.orders;
    final editable = orders.cartEditable && !orders.cartSyncing;
    final details = [
      ...item.optionLabels,
      for (final topping in item.toppings)
        '${topping.topping.name} x${topping.quantity}',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductThumb(product: item.product, size: 56, radius: 12),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Text(
                      item.product.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      formatVnd(item.totalPrice),
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (details.isNotEmpty)
                  Text(
                    details.join(' · '),
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                if (item.note.trim().isNotEmpty)
                  Text(
                    'Ghi chú: ${item.note.trim()}',
                    style: const TextStyle(
                      color: AppColors.outline,
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                const SizedBox(height: 4),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 2,
                  children: [
                    _Step(
                      key: ValueKey('cart-dec-${item.id}'),
                      icon: item.quantity == 1
                          ? Icons.delete_outline
                          : Icons.remove,
                      tooltip: item.quantity == 1 ? 'Xóa món' : 'Giảm số lượng',
                      onPressed: editable
                          ? () => orders.setQuantity(item.id, item.quantity - 1)
                          : null,
                    ),
                    Text(
                      '${item.quantity}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    _Step(
                      key: ValueKey('cart-inc-${item.id}'),
                      icon: Icons.add,
                      tooltip: 'Tăng số lượng',
                      onPressed: editable
                          ? () => orders.setQuantity(item.id, item.quantity + 1)
                          : null,
                    ),
                    _Step(
                      key: ValueKey('cart-edit-${item.id}'),
                      icon: Icons.edit_outlined,
                      tooltip: 'Sửa tùy chọn',
                      onPressed: editable
                          ? () => openProductSheet(
                              context,
                              hub,
                              item.product,
                              initial: item,
                            )
                          : null,
                    ),
                    _Step(
                      key: ValueKey('cart-del-${item.id}'),
                      icon: Icons.close,
                      tooltip: 'Xóa khỏi giỏ',
                      onPressed: editable
                          ? () => orders.setQuantity(item.id, 0)
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon, size: 20),
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
  );
}

class _SubmitArea extends StatelessWidget {
  const _SubmitArea({required this.hub, this.onSubmitted});
  final CustomerHub hub;
  final VoidCallback? onSubmitted;

  Future<void> _submit(BuildContext context) async {
    final order = await hub.orders.submit();
    if (order != null && context.mounted) onSubmitted?.call();
  }

  @override
  Widget build(BuildContext context) {
    final orders = hub.orders;
    final state = orders.submitState;
    final busy = state == SubmitState.submitting;
    final blocked = !orders.canOrderMore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state == SubmitState.failed || state == SubmitState.unknown)
          Container(
            key: const ValueKey('cart-submit-error'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: state == SubmitState.unknown
                  ? AppColors.secondaryFixed
                  : AppColors.errorContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  state == SubmitState.unknown
                      ? Icons.sync_problem
                      : Icons.error_outline,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    orders.submitError ?? 'Chưa gửi được đơn.',
                    style: const TextStyle(fontSize: 12, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        if (blocked && state == SubmitState.idle)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Phiên bàn hiện không nhận thêm món (đã thanh toán hoặc đã khóa).',
              style: TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),
        FilledButton.icon(
          key: const ValueKey('cart-submit'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: busy || blocked ? null : () => _submit(context),
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Icon(state == SubmitState.unknown ? Icons.sync : Icons.send),
          label: Text(switch (state) {
            SubmitState.submitting => 'Đang gửi…',
            SubmitState.unknown => 'Kiểm tra và gửi lại',
            SubmitState.failed => 'Thử lại',
            SubmitState.idle =>
              'Đặt món (${formatVnd((orders.cartTotal - orders.promotionDiscount).clamp(0, orders.cartTotal))})',
          }),
        ),
      ],
    );
  }
}
