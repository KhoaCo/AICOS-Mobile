import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'table_filter_controls.dart';

class MainTableFilters extends StatelessWidget {
  const MainTableFilters({
    required this.searchController,
    required this.areas,
    required this.areaId,
    required this.status,
    required this.counts,
    required this.onSearch,
    required this.onArea,
    required this.onStatus,
    this.takeawaySelected = false,
    this.onTakeaway,
    super.key,
  });
  final TextEditingController searchController;
  final List<MainTableArea> areas;
  final String? areaId, status;
  final Map<String, int> counts;
  final ValueChanged<String> onSearch;
  final ValueChanged<String?> onArea, onStatus;
  final bool takeawaySelected;
  final VoidCallback? onTakeaway;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 9),
    decoration: const BoxDecoration(
      color: AppColors.surface,
      border: Border(bottom: BorderSide(color: AppColors.surfaceContainerHigh)),
    ),
    child: Column(
      children: [
        SizedBox(
          height: 40,
          child: TextField(
            controller: searchController,
            onChanged: onSearch,
            textCapitalization: TextCapitalization.characters,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: takeawaySelected
                  ? 'Tìm MV hoặc mã đơn mang về...'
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
                      onPressed: () {
                        searchController.clear();
                        onSearch('');
                      },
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
        TableFilterRow(
          children: [
            TableFilterChip(
              label:
                  'Tất cả (${areas.fold<int>(0, (n, a) => n + a.tables.length)})',
              selected: areaId == null && !takeawaySelected,
              strong: true,
              onTap: () => onArea(null),
            ),
            for (final area in areas)
              TableFilterChip(
                label: '${area.name} (${area.tables.length})',
                selected: areaId == area.id,
                strong: true,
                onTap: () => onArea(area.id),
              ),
            TableFilterChip(
              label: 'Mang về',
              selected: takeawaySelected,
              strong: true,
              onTap: onTakeaway,
            ),
          ],
        ),
        if (!takeawaySelected) ...[
          const SizedBox(height: 7),
          TableFilterRow(
            leading: const Padding(
              padding: EdgeInsets.only(right: 2),
              child: Text(
                'Lọc:',
                style: TextStyle(color: AppColors.outline, fontSize: 11),
              ),
            ),
            children: [
              TableFilterChip(
                label: 'Tất cả',
                selected: status == null,
                onTap: () => onStatus(null),
              ),
              for (final entry in const {
                'Available': 'Trống',
                'Occupied': 'Có khách',
                'OutOfService': 'Ngừng phục vụ',
              }.entries)
                TableFilterChip(
                  label: '${entry.value} (${counts[entry.key] ?? 0})',
                  selected: status == entry.key,
                  dotColor: entry.key == 'Available'
                      ? AppColors.tertiary
                      : entry.key == 'Occupied'
                      ? AppColors.secondary
                      : AppColors.outline,
                  onTap: () => onStatus(entry.key),
                ),
            ],
          ),
          const SizedBox(height: 7),
          TableFilterRow(
            leading: const Padding(
              padding: EdgeInsets.only(right: 2),
              child: Text(
                'Vận hành:',
                style: TextStyle(color: AppColors.outline, fontSize: 11),
              ),
            ),
            children: [
              for (final state in TableOperationalStatus.values)
                Tooltip(
                  message: 'Chưa có dữ liệu trạng thái vận hành theo bàn.',
                  child: TableFilterChip(
                    label: state.label,
                    selected: false,
                    onTap: null,
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}
