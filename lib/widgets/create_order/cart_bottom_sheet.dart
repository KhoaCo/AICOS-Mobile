import 'package:flutter/material.dart';
import '../../controllers/create_order_controller.dart';
import '../../models/order_creation_models.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import '../adaptive_sheet_body.dart';
import 'cart_sheet_header.dart';
import 'cart_sheet_footer.dart';

class CartBottomSheet extends StatelessWidget {
  const CartBottomSheet({
    required this.table,
    required this.controller,
    required this.onEdit,
    required this.onConfirm,
    this.isTakeaway = false,
    super.key,
  });
  final TableModel? table;
  final CreateOrderController controller;
  final ValueChanged<CartItem> onEdit;
  final VoidCallback onConfirm;
  final bool isTakeaway;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: LayoutBuilder(
      builder: (context, viewport) => DraggableScrollableSheet(
        initialChildSize: .72,
        minChildSize: .45,
        maxChildSize: .9,
        expand: false,
        builder: (context, scrollController) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) => AdaptiveSheetBody(
            // Choose against the minimum extent so dragging never swaps the list.
            scrollAll:
                viewport.maxHeight * .45 <
                MediaQuery.textScalerOf(context).scale(400),
            controller: scrollController,
            padding: const EdgeInsets.all(14),
            header: CartSheetHeader(table: table, isTakeaway: isTakeaway),
            footer: CartSheetFooter(
              controller: controller,
              onConfirm: onConfirm,
            ),
            children: [
              if (controller.cart.isEmpty) const _EmptyCart(),
              for (final item in controller.cart)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _CartItemCard(
                    item: item,
                    canIncrease:
                        !controller.usesBackendCategories || item.quantity < 99,
                    onEdit: () => onEdit(item),
                    onRemove: () => controller.removeItem(item.id),
                    onQuantityChanged: (delta) =>
                        controller.changeQuantity(item.id, delta),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.onEdit,
    required this.onRemove,
    required this.onQuantityChanged,
    required this.canIncrease,
  });
  final CartItem item;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final ValueChanged<int> onQuantityChanged;
  final bool canIncrease;

  @override
  Widget build(BuildContext context) {
    final toppings = item.toppings
        .map(
          (entry) =>
              '${entry.topping.name}${entry.quantity > 1 ? ' x${entry.quantity}' : ''}',
        )
        .join(', ');
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceContainerHighest),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.product.icon, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.product.name,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      item.optionLabels.join(' · '),
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 9,
                      ),
                    ),
                    if (toppings.isNotEmpty)
                      Text(
                        '+ $toppings',
                        style: const TextStyle(
                          color: AppColors.secondary,
                          fontSize: 9,
                        ),
                      ),
                    if (item.note.trim().isNotEmpty)
                      Text(
                        'Ghi chú: ${item.note}',
                        style: const TextStyle(
                          color: AppColors.secondary,
                          fontSize: 9,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Sửa món',
                onPressed: onEdit,
                style: IconButton.styleFrom(
                  minimumSize: const Size(34, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              IconButton(
                tooltip: 'Xóa món',
                onPressed: onRemove,
                style: IconButton.styleFrom(
                  minimumSize: const Size(34, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                  size: 18,
                ),
              ),
            ],
          ),
          const Divider(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_money(item.unitPrice)} / món',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Giảm số lượng trong giỏ',
                onPressed: () => onQuantityChanged(-1),
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.remove, size: 16),
              ),
              SizedBox(
                width: 26,
                child: Text(
                  '${item.quantity}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Tăng số lượng trong giỏ',
                onPressed: canIncrease ? () => onQuantityChanged(1) : null,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                icon: const Icon(Icons.add, size: 16),
              ),
              const SizedBox(width: 8),
              Text(
                _money(item.totalPrice),
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();
  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.shopping_cart_outlined, color: AppColors.outline, size: 36),
        SizedBox(height: 7),
        Text(
          'Chưa có món nào trong giỏ',
          style: TextStyle(color: AppColors.outline, fontSize: 12),
        ),
      ],
    ),
  );
}

String _money(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
