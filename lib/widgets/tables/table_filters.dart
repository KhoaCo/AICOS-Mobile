import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class TableFilters extends StatelessWidget {
  const TableFilters({
    required this.searchController,
    required this.selectedArea,
    required this.selectedStatus,
    required this.areaCounts,
    required this.statusCounts,
    required this.takeawayCount,
    required this.takeawaySelected,
    required this.onSearchChanged,
    required this.onAreaChanged,
    required this.onTakeawaySelected,
    required this.onStatusChanged,
    required this.onClearSearch,
    super.key,
  });

  final TextEditingController searchController;
  final TableArea? selectedArea;
  final TableStatus? selectedStatus;
  final Map<TableArea, int> areaCounts;
  final Map<TableStatus, int> statusCounts;
  final int takeawayCount;
  final bool takeawaySelected;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<TableArea?> onAreaChanged;
  final VoidCallback onTakeawaySelected;
  final ValueChanged<TableStatus?> onStatusChanged;
  final VoidCallback onClearSearch;

  @override
  Widget build(BuildContext context) {
    final total = areaCounts.values.fold<int>(0, (sum, count) => sum + count);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 9),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.surfaceContainerHigh),
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: takeawaySelected
                    ? 'Tìm mã đơn hoặc tên khách...'
                    : 'Tìm số bàn: S01, L02, B03...',
                hintStyle: const TextStyle(
                  color: AppColors.outline,
                  fontSize: 12,
                ),
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.outline,
                  size: 19,
                ),
                suffixIcon: searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        onPressed: onClearSearch,
                        icon: const Icon(Icons.cancel, size: 17),
                      ),
                filled: true,
                fillColor: AppColors.surfaceContainer,
                contentPadding: EdgeInsets.zero,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _HorizontalFilters(
            children: [
              _FilterChip(
                label: 'Tất cả ($total)',
                selected: selectedArea == null && !takeawaySelected,
                strong: true,
                onTap: () => onAreaChanged(null),
              ),
              for (final area in TableArea.values)
                _FilterChip(
                  label: '${area.label} (${areaCounts[area] ?? 0})',
                  selected: !takeawaySelected && selectedArea == area,
                  strong: true,
                  onTap: () => onAreaChanged(area),
                ),
              _FilterChip(
                label: 'Mang về ($takeawayCount)',
                selected: takeawaySelected,
                strong: true,
                onTap: onTakeawaySelected,
              ),
            ],
          ),
          if (!takeawaySelected) ...[
            const SizedBox(height: 7),
            _HorizontalFilters(
              leading: const Padding(
                padding: EdgeInsets.only(right: 2),
                child: Text(
                  'Lọc:',
                  style: TextStyle(color: AppColors.outline, fontSize: 11),
                ),
              ),
              children: [
                _FilterChip(
                  label: 'Tất cả',
                  selected: selectedStatus == null,
                  onTap: () => onStatusChanged(null),
                ),
                for (final status in TableStatus.values)
                  _FilterChip(
                    label: '${status.label} (${statusCounts[status] ?? 0})',
                    selected: selectedStatus == status,
                    dotColor: _statusColor(status),
                    onTap: () => onStatusChanged(status),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static Color _statusColor(TableStatus status) => switch (status) {
    TableStatus.vacant => AppColors.tertiary,
    TableStatus.occupied => AppColors.secondary,
    TableStatus.cleaning => AppColors.outline,
  };
}

class _HorizontalFilters extends StatelessWidget {
  const _HorizontalFilters({required this.children, this.leading});

  final List<Widget> children;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ?leading,
            for (var index = 0; index < children.length; index++) ...[
              if (index > 0) const SizedBox(width: 6),
              children[index],
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.strong = false,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool strong;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final selectedBackground = strong
        ? AppColors.primary
        : AppColors.primaryFixed;
    final selectedForeground = strong ? Colors.white : AppColors.primary;
    return Material(
      color: selected
          ? selectedBackground
          : strong
          ? AppColors.surfaceContainer
          : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(strong ? 8 : 999),
        side: strong
            ? BorderSide.none
            : BorderSide(
                color: selected
                    ? const Color(0xFFEABDA0)
                    : AppColors.surfaceContainerHighest,
              ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(strong ? 8 : 999),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: strong ? 12 : 10,
            vertical: strong ? 7 : 5,
          ),
          child: Row(
            children: [
              if (dotColor != null) ...[
                CircleAvatar(radius: 3.5, backgroundColor: dotColor),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? selectedForeground
                      : AppColors.onSurfaceVariant,
                  fontSize: strong ? 12 : 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
