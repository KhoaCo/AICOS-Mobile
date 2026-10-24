import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class TableScreenHeader extends StatelessWidget {
  const TableScreenHeader({
    required this.tableCount,
    required this.takeawayCount,
    this.showTakeaway = true,
    super.key,
  });

  final int tableCount;
  final int takeawayCount;
  final bool showTakeaway;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.table_restaurant,
              color: Colors.white,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sơ đồ bàn',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'AICOS Coffee Q.1 · $tableCount bàn${showTakeaway ? ' · $takeawayCount đơn mang về' : ''}',
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const IconButton(
            onPressed: null,
            icon: Icon(
              Icons.notifications_outlined,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primaryFixed,
            child: Icon(Icons.person, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}
