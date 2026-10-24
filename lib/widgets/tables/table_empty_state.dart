import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TableEmptyState extends StatelessWidget {
  const TableEmptyState({this.takeaway = false, super.key});

  final bool takeaway;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.surfaceContainer,
              child: Icon(Icons.search_off, color: AppColors.outline, size: 28),
            ),
            const SizedBox(height: 10),
            Text(
              takeaway
                  ? 'Không tìm thấy đơn mang về'
                  : 'Không tìm thấy bàn phù hợp',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              takeaway
                  ? 'Thử tìm MV-901, mã nhận đơn hoặc tên khách.'
                  : 'Thử tìm S01, L02, B03 hoặc chọn lại bộ lọc.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.outline, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
