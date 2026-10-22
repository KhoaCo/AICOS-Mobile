import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class OrderConfirmationSheet extends StatelessWidget {
  const OrderConfirmationSheet({
    required this.table,
    required this.guestCount,
    required this.items,
    required this.isSubmitting,
    required this.onBack,
    required this.onSubmit,
    this.isTakeaway = false,
    this.customerName,
    super.key,
  });

  final TableModel? table;
  final int guestCount;
  final List<CartItem> items;
  final bool isSubmitting;
  final VoidCallback onBack;
  final VoidCallback onSubmit;
  final bool isTakeaway;
  final String? customerName;

  @override
  Widget build(BuildContext context) {
    final quantity = items.fold<int>(0, (sum, item) => sum + item.quantity);
    final total = items.fold<int>(0, (sum, item) => sum + item.totalPrice);
    final isNewOrder = table?.status == TableStatus.vacant;
    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: .88,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 11),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  bottom: BorderSide(color: AppColors.surfaceContainer),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppColors.secondary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Xác nhận gửi đơn đến Bar',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Lượt order sẽ được chuyển ngay đến quầy pha chế',
                          style: TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Đóng xác nhận đơn',
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _TableCard(
                    table: table,
                    guestCount: guestCount,
                    isNewOrder: isNewOrder,
                    isTakeaway: isTakeaway,
                    customerName: customerName,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Danh sách món gửi pha chế:',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '$quantity món',
                        style: const TextStyle(
                          color: AppColors.onSurfaceVariant,
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.surfaceContainerHighest,
                      ),
                    ),
                    child: Column(
                      children: [
                        for (var index = 0; index < items.length; index++) ...[
                          _ConfirmItem(item: items[index]),
                          if (index < items.length - 1)
                            const Divider(height: 1),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.surfaceContainer),
                    ),
                    child: Column(
                      children: [
                        _PriceLine(label: 'Tạm tính tiền món:', value: total),
                        const Divider(height: 14),
                        _PriceLine(
                          label: 'Tổng cộng lượt order:',
                          value: total,
                          emphasized: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8EB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFBD38D)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 17,
                          color: AppColors.secondary,
                        ),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Lưu ý nghiệp vụ: ',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                TextSpan(
                                  text:
                                      'Sau khi gửi, order chuyển sang “Chờ Bar”. Nhân viên không tự đánh dấu xong món, phát hành bill hay thu tiền tại bước này.',
                                ),
                              ],
                            ),
                            style: TextStyle(
                              color: Color(0xFF744210),
                              fontSize: 9,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: AppColors.surfaceContainerHighest),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isSubmitting ? null : onBack,
                      child: const Text(
                        'Quay lại sửa',
                        style: TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isSubmitting ? null : onSubmit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.tertiary,
                      ),
                      icon: const Icon(Icons.soup_kitchen_outlined, size: 16),
                      label: const Text(
                        'Xác nhận gửi Bar',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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
}

class _TableCard extends StatelessWidget {
  const _TableCard({
    required this.table,
    required this.guestCount,
    required this.isNewOrder,
    required this.isTakeaway,
    this.customerName,
  });
  final TableModel? table;
  final int guestCount;
  final bool isNewOrder;
  final bool isTakeaway;
  final String? customerName;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.surfaceContainerHighest),
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            isTakeaway ? 'MV' : table!.code,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'SpaceGrotesk',
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isTakeaway
                    ? 'Đơn mang về · Nhận tại quầy'
                    : 'Bàn ${table!.code} · ${table!.area.label}',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                isTakeaway
                    ? '${customerName?.trim().isEmpty ?? true ? 'Khách lẻ' : customerName!.trim()} · Không giao hàng'
                    : '$guestCount khách · ${isNewOrder ? 'Đơn đầu tiên' : 'Gọi bổ sung lượt ${table!.orders.length + 1}'}',
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: isNewOrder
                ? AppColors.secondaryContainer
                : AppColors.tertiaryFixed,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            isTakeaway
                ? 'Mang về'
                : isNewOrder
                ? 'Đơn mới'
                : 'Gọi thêm món',
            style: TextStyle(
              color: isTakeaway || isNewOrder
                  ? AppColors.secondary
                  : AppColors.tertiary,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ConfirmItem extends StatelessWidget {
  const _ConfirmItem({required this.item});
  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final options = [
      'Size ${item.size.name}',
      if (item.sugar != null) '${item.sugar} đường',
      if (item.ice != null) item.ice!,
    ].join(' · ');
    final toppings = item.toppings
        .map(
          (entry) =>
              '${entry.topping.name}${entry.quantity > 1 ? ' x${entry.quantity}' : ''}',
        )
        .join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${item.quantity}x',
            style: const TextStyle(
              color: AppColors.primary,
              fontFamily: 'SpaceGrotesk',
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  options,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 8,
                  ),
                ),
                if (toppings.isNotEmpty)
                  Text(
                    '+ Topping: $toppings',
                    style: const TextStyle(
                      color: AppColors.secondary,
                      fontSize: 8,
                    ),
                  ),
                if (item.note.trim().isNotEmpty)
                  Text(
                    'Ghi chú: “${item.note.trim()}”',
                    style: const TextStyle(
                      color: AppColors.secondary,
                      fontSize: 8,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            _money(item.totalPrice),
            style: const TextStyle(
              color: AppColors.primary,
              fontFamily: 'SpaceGrotesk',
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({
    required this.label,
    required this.value,
    this.emphasized = false,
  });
  final String label;
  final int value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: emphasized ? AppColors.primary : AppColors.onSurfaceVariant,
            fontSize: emphasized ? 12 : 10,
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
      Text(
        _money(value),
        style: TextStyle(
          color: emphasized ? AppColors.secondary : AppColors.onSurface,
          fontFamily: 'SpaceGrotesk',
          fontSize: emphasized ? 15 : 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

String _money(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
