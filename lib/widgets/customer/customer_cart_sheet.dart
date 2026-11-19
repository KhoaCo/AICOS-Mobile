import 'package:flutter/material.dart';

import '../../controllers/customer_cart_controller.dart';
import '../../models/customer_models.dart';
import '../../models/order_creation_models.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'customer_voucher_field.dart';
import 'pickup_slot_picker.dart';

/// What the customer chose in the cart; the menu screen places the order and opens the payment.
class CustomerCheckout {
  const CustomerCheckout({required this.takeaway, this.slot});

  final bool takeaway;
  final PickupSlot? slot;
}

/// The cart as a bottom sheet: lines with quantity, voucher (members), the "Đặt mang đi" choice at a table (members), the pickup
/// time for takeaway and the total. Pops a [CustomerCheckout].
class CustomerCartSheet extends StatefulWidget {
  const CustomerCartSheet({
    required this.cart,
    required this.repository,
    required this.branch,
    required this.member,
    required this.atTable,
    required this.onEdit,
    super.key,
  });

  final CustomerCartController cart;
  final CustomerRepository repository;
  final CustomerBranch branch;
  final bool member;

  /// Ordering from a table QR. False on the takeaway tab, where a pickup time is always needed.
  final bool atTable;
  final ValueChanged<CartItem> onEdit;

  @override
  State<CustomerCartSheet> createState() => _CustomerCartSheetState();
}

class _CustomerCartSheetState extends State<CustomerCartSheet> {
  late var _takeaway = !widget.atTable;
  PickupSlot? _slot;

  bool get _ready => !widget.cart.isEmpty && (!_takeaway || _slot != null);

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .85,
      maxChildSize: .95,
      minChildSize: .5,
      builder: (context, scroll) => ListenableBuilder(
        listenable: widget.cart,
        builder: (context, _) {
          final cart = widget.cart;
          return Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Giỏ hàng (${cart.count} món)',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!cart.isEmpty)
                      TextButton(
                        onPressed: cart.clear,
                        child: const Text('Xóa hết'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: cart.isEmpty
                    ? const Center(
                        child: Text(
                          'Giỏ hàng trống. Chọn món để bắt đầu.',
                          style: TextStyle(color: AppColors.onSurfaceVariant),
                        ),
                      )
                    : ListView(
                        controller: scroll,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        children: [
                          for (final item in cart.items)
                            _CartLine(
                              item: item,
                              cart: cart,
                              onEdit: () => widget.onEdit(item),
                            ),
                          const SizedBox(height: 8),
                          if (widget.member)
                            CustomerVoucherField(
                              cart: cart,
                              repository: widget.repository,
                            ),
                          if (widget.member && widget.atTable)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _takeaway,
                              onChanged: (v) => setState(() {
                                _takeaway = v;
                                _slot = null;
                              }),
                              title: const Text(
                                'Đặt mang đi',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              subtitle: const Text(
                                'Mua thêm mang về, hẹn giờ lấy tại quầy',
                              ),
                            ),
                          if (_takeaway) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Giờ nhận hàng · ${widget.branch.name}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            PickupSlotPicker(
                              repository: widget.repository,
                              branch: widget.branch,
                              selected: _slot,
                              onChanged: (slot) => setState(() => _slot = slot),
                            ),
                          ],
                          if (!widget.member && widget.atTable)
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'Đăng nhập để tích điểm và dùng mã giảm giá cho đơn này.',
                                style: TextStyle(
                                  color: AppColors.secondary,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              _Totals(
                cart: cart,
                label: _takeaway
                    ? 'Đặt mang đi và thanh toán'
                    : 'Đặt món và thanh toán',
                hint: _takeaway && _slot == null && !cart.isEmpty
                    ? 'Chọn giờ nhận hàng trước khi đặt'
                    : null,
                onSubmit: _ready
                    ? () => Navigator.pop(
                        context,
                        CustomerCheckout(takeaway: _takeaway, slot: _slot),
                      )
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine({
    required this.item,
    required this.cart,
    required this.onEdit,
  });

  final CartItem item;
  final CustomerCartController cart;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final options = [
      ...item.optionLabels,
      for (final t in item.toppings) t.topping.name,
      if (item.note.isNotEmpty) '"${item.note}"',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceContainerHighest),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: InkWell(
              onTap: onEdit,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.product.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    options.join(' · '),
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatVnd(item.totalPrice),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Bớt 1',
                onPressed: () => cart.setQuantity(item.id, item.quantity - 1),
                icon: Icon(
                  item.quantity == 1
                      ? Icons.delete_outline
                      : Icons.remove_circle_outline,
                  size: 22,
                ),
              ),
              Text(
                '${item.quantity}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              IconButton(
                tooltip: 'Thêm 1',
                onPressed: () => cart.setQuantity(item.id, item.quantity + 1),
                icon: const Icon(Icons.add_circle_outline, size: 22),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({
    required this.cart,
    required this.label,
    required this.onSubmit,
    this.hint,
  });

  final CustomerCartController cart;
  final String label;
  final String? hint;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.surfaceContainerHighest),
        ),
      ),
      child: Column(
        children: [
          if (cart.discount > 0) _row('Tạm tính', formatVnd(cart.subtotal)),
          if (cart.discount > 0)
            _row(
              'Giảm giá',
              '-${formatVnd(cart.discount)}',
              color: AppColors.tertiary,
            ),
          _row('Tổng cộng', formatVnd(cart.total), bold: true),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                hint!,
                style: const TextStyle(color: AppColors.error, fontSize: 12),
              ),
            ),
          const SizedBox(height: 10),
          FilledButton(
            key: const Key('cart-submit'),
            onPressed: onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  fontSize: bold ? 16 : 14,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: color ?? AppColors.onSurface,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                fontSize: bold ? 18 : 14,
              ),
            ),
          ],
        ),
      );
}
