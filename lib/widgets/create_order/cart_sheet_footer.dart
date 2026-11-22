import 'package:flutter/material.dart';
import '../../controllers/create_order_controller.dart';
import '../../theme/app_theme.dart';
import 'customization_options.dart';

class CartSheetFooter extends StatelessWidget {
  const CartSheetFooter({
    required this.controller,
    required this.onConfirm,
    super.key,
  });
  final CreateOrderController controller;
  final VoidCallback onConfirm;
  @override
  Widget build(BuildContext context) => Container(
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
          Text(error, style: const TextStyle(color: AppColors.error)),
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
              formatOrderMoney(controller.totalPrice),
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
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
