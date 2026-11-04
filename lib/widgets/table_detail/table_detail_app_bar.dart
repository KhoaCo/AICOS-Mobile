import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

enum TableDetailMenuAction {
  moveTable,
  mergeTable,
  splitBill,
  adjustBill,
  operationHistory,
  endSession,
}

class TableDetailAppBar extends StatelessWidget implements PreferredSizeWidget {
  const TableDetailAppBar({
    required this.table,
    required this.canManageOperations,
    required this.onBack,
    required this.onSelected,
    this.showActions = true,
    this.branchLabel = 'AICOS Coffee · Chi nhánh Q.1',
    super.key,
  });

  final TableModel table;
  final bool canManageOperations;
  final VoidCallback onBack;
  final ValueChanged<TableDetailMenuAction> onSelected;
  final bool showActions;
  final String branchLabel;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        tooltip: 'Quay lại',
        onPressed: onBack,
        icon: const Icon(Icons.arrow_back),
      ),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chi tiết bàn ${table.code}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          Text(
            branchLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
      actions: [
        const CircleAvatar(
          radius: 17,
          backgroundColor: AppColors.primaryFixed,
          child: Icon(Icons.person, color: AppColors.primary, size: 20),
        ),
        if (table.status == TableStatus.occupied && showActions)
          PopupMenuButton<TableDetailMenuAction>(
            tooltip: 'Thao tác bàn',
            icon: const Icon(Icons.more_vert),
            onSelected: onSelected,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: TableDetailMenuAction.moveTable,
                enabled: canManageOperations,
                child: const _MenuLabel(
                  icon: Icons.swap_horiz,
                  label: 'Chuyển bàn',
                ),
              ),
              PopupMenuItem(
                value: TableDetailMenuAction.mergeTable,
                enabled: canManageOperations,
                child: const _MenuLabel(
                  icon: Icons.call_merge,
                  label: 'Ghép bàn',
                ),
              ),
              PopupMenuItem(
                value: TableDetailMenuAction.splitBill,
                enabled: canManageOperations,
                child: const _MenuLabel(
                  icon: Icons.call_split,
                  label: 'Tách bill',
                ),
              ),
              PopupMenuItem(
                value: TableDetailMenuAction.adjustBill,
                enabled: canManageOperations,
                child: const _MenuLabel(
                  icon: Icons.edit_document,
                  label: 'Điều chỉnh bill',
                ),
              ),
              const PopupMenuItem(
                value: TableDetailMenuAction.operationHistory,
                child: _MenuLabel(
                  icon: Icons.history,
                  label: 'Lịch sử thao tác',
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: TableDetailMenuAction.endSession,
                enabled: canManageOperations && table.unpaidAmount == 0,
                child: _MenuLabel(
                  icon: Icons.stop_circle_outlined,
                  label: table.unpaidAmount == 0
                      ? 'Kết thúc phiên phục vụ'
                      : 'Kết thúc phiên (còn bill chưa thanh toán)',
                  destructive: true,
                ),
              ),
            ],
          )
        else
          const SizedBox(width: 12),
      ],
    );
  }
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel({
    required this.icon,
    required this.label,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.error : AppColors.onSurface;
    return Row(
      children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            style: TextStyle(color: color, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
