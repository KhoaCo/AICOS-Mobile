import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

enum TakeawayAreaCardType { orders, create }

class TakeawayAreaCard extends StatelessWidget {
  const TakeawayAreaCard({
    required this.type,
    required this.onPressed,
    this.orderCount = 0,
    this.readyCount = 0,
    this.countsKnown = true,
    super.key,
  });

  final TakeawayAreaCardType type;
  final VoidCallback onPressed;
  final int orderCount;
  final int readyCount;
  final bool countsKnown;

  bool get _isCreate => type == TakeawayAreaCardType.create;

  @override
  Widget build(BuildContext context) {
    final foreground = _isCreate ? AppColors.tertiary : AppColors.secondary;
    final background = _isCreate
        ? const Color(0xFFE8F5E9)
        : const Color(0xFFFFF3E6);
    final border = _isCreate
        ? AppColors.tertiaryFixed
        : const Color(0xB3FDBD77);

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isCreate ? '+' : 'MV',
                      style: TextStyle(
                        color: foreground,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: foreground,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _isCreate ? 'TẠI QUẦY' : 'HOẠT ĐỘNG',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    _isCreate
                        ? Icons.add_shopping_cart_outlined
                        : Icons.takeout_dining_outlined,
                    size: 14,
                    color: foreground,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _isCreate
                          ? 'Đơn mới'
                          : countsKnown
                          ? '$orderCount đơn'
                          : 'Xem danh sách',
                      style: TextStyle(color: foreground, fontSize: 11),
                    ),
                  ),
                  if (!_isCreate)
                    Text(
                      countsKnown ? '$readyCount sẵn sàng' : 'Tại quầy',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Expanded(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    _isCreate
                        ? 'Khách nhận món trực tiếp tại quầy'
                        : 'Theo dõi mã nhận món và trạng thái Bar',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 9,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                height: 32,
                child: FilledButton.icon(
                  key: ValueKey(
                    _isCreate ? 'takeaway-area-create' : 'takeaway-area-view',
                  ),
                  onPressed: onPressed,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    backgroundColor: foreground,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: Icon(
                    _isCreate ? Icons.add : Icons.receipt_long_outlined,
                    size: 14,
                  ),
                  label: Text(
                    _isCreate ? 'Tạo đơn' : 'Xem danh sách',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
