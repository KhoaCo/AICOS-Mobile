import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'guest_count_selector.dart';

class CreateOrderHeader extends StatelessWidget {
  const CreateOrderHeader({
    required this.table,
    required this.guestCount,
    required this.onBack,
    required this.onGuestChanged,
    this.isTakeaway = false,
    super.key,
  });

  final TableModel? table;
  final int guestCount;
  final VoidCallback onBack;
  final ValueChanged<int> onGuestChanged;
  final bool isTakeaway;

  bool get isNewOrder => table?.status == TableStatus.vacant;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 1,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 9),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Quay lại',
                    onPressed: onBack,
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AppColors.primary,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isTakeaway
                              ? 'Tạo đơn mang về'
                              : isNewOrder
                              ? 'Tạo đơn mới'
                              : 'Gọi thêm món',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isTakeaway
                              ? 'Nhận tại quầy · Không giao hàng'
                              : '${table!.areaName ?? table!.area.label} · ${table!.seatCount} ghế tham khảo · ${table!.status.label}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      isTakeaway ? 'MANG VỀ' : table!.code,
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      isTakeaway
                          ? Icons.takeout_dining_outlined
                          : Icons.group_outlined,
                      color: AppColors.secondary,
                      size: 19,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isTakeaway ? 'Hình thức phục vụ' : 'Số lượng khách',
                            style: const TextStyle(
                              color: AppColors.onSurfaceVariant,
                              fontSize: 9,
                            ),
                          ),
                          Text(
                            isTakeaway
                                ? 'Khách nhận món trực tiếp tại quầy'
                                : isNewOrder
                                ? '$guestCount khách'
                                : '${table!.guestCount} khách hiện tại',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isTakeaway)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'TẠI QUẦY',
                          style: TextStyle(
                            color: AppColors.secondary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else if (isNewOrder)
                      GuestCountSelector(
                        value: guestCount,
                        onChanged: onGuestChanged,
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.tertiaryFixed,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Lượt gọi ${table!.orders.length + 1}',
                          style: const TextStyle(
                            color: AppColors.tertiary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
