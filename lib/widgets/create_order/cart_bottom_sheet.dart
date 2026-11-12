import 'package:flutter/material.dart';

import '../../controllers/create_order_controller.dart';
import '../../models/order_creation_models.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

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
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        initialChildSize: .72,
        minChildSize: .45,
        maxChildSize: .9,
        expand: false,
        builder: (context, scrollController) => AnimatedBuilder(
          animation: controller,
          builder: (context, _) => Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Flexible(
                                child: Text(
                                  'Giỏ hàng món',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isTakeaway
                                      ? 'MANG VỀ · TẠI QUẦY'
                                      : '${table!.code} · ${table!.status == TableStatus.vacant ? 'Đơn mới' : 'Lượt ${table!.orders.length + 1}'}',
                                  style: const TextStyle(
                                    color: AppColors.secondary,
                                    fontFamily: 'SpaceGrotesk',
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Text(
                            'Kiểm tra chi tiết món & ghi chú trước khi gửi Bar',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.onSurfaceVariant,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Đóng giỏ hàng',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: controller.cart.isEmpty
                    ? const _EmptyCart()
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.all(14),
                        itemCount: controller.cart.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 9),
                        itemBuilder: (context, index) {
                          final item = controller.cart[index];
                          return _CartItemCard(
                            item: item,
                            canIncrease:
                                !controller.usesBackendCategories ||
                                item.quantity < 99,
                            onEdit: () => onEdit(item),
                            onRemove: () => controller.removeItem(item.id),
                            onQuantityChanged: (delta) =>
                                controller.changeQuantity(item.id, delta),
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 9, 14, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 8,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    if (controller.cartError case final error?)
                      Text(
                        error,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Tổng số lượng món:',
                            style: TextStyle(
                              color: AppColors.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        Text(
                          '${controller.totalQuantity} món',
                          style: const TextStyle(
                            color: AppColors.onSurface,
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Tiền hàng tạm tính:',
                            style: TextStyle(
                              color: AppColors.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        Text(
                          _money(controller.totalPrice),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      '* Quy trình AICOS: Sau khi gửi, Bar sẽ nhận đơn pha chế và hệ thống chỉ phát hành bill khi đủ điều kiện nghiệp vụ.',
                      style: TextStyle(
                        color: AppColors.outline,
                        fontSize: 8,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text(
                              '+ Chọn thêm',
                              style: TextStyle(fontSize: 10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed:
                                controller.cart.isEmpty ||
                                    controller.cartValidationError != null
                                ? null
                                : onConfirm,
                            icon: const Icon(Icons.arrow_forward, size: 15),
                            label: const Text(
                              'Xác nhận đơn',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
