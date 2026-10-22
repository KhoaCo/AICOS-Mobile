import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class PendingPaymentsSheet extends StatelessWidget {
  const PendingPaymentsSheet({
    required this.tables,
    required this.onSelected,
    super.key,
  });

  final List<TableModel> tables;
  final ValueChanged<TableModel> onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Bill chờ thanh toán (${tables.length})',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: tables.isEmpty
                ? const Center(child: Text('Không có bill chờ thanh toán.'))
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: tables.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final table = tables[index];
                      return Material(
                        color: AppColors.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(
                              color: AppColors.outlineVariant,
                            ),
                          ),
                          leading: CircleAvatar(
                            backgroundColor: AppColors.secondaryFixed,
                            child: Text(
                              table.code,
                              style: const TextStyle(
                                color: AppColors.onSecondaryContainer,
                                fontFamily: 'SpaceGrotesk',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(
                            '${table.orders.length} lượt order · ${table.guestCount} khách',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'Còn ${_currency(table.unpaidAmount)}',
                            style: const TextStyle(
                              color: AppColors.secondary,
                              fontSize: 11,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => onSelected(table),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  static String _currency(int value) {
    final digits = value.toString();
    final result = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) result.write('.');
      result.write(digits[index]);
    }
    return '$resultđ';
  }
}
