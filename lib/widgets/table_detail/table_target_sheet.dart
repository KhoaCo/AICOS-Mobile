import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

enum TableTargetMode { move, merge }

class TableTargetSheet extends StatefulWidget {
  const TableTargetSheet({
    required this.source,
    required this.targets,
    required this.mode,
    this.description,
    super.key,
  });

  final TableModel source;
  final List<TableModel> targets;
  final TableTargetMode mode;
  final String? description;

  @override
  State<TableTargetSheet> createState() => _TableTargetSheetState();
}

class _TableTargetSheetState extends State<TableTargetSheet> {
  String? _area;
  TableModel get source => widget.source;
  TableTargetMode get mode => widget.mode;
  String? get description => widget.description;
  List<TableModel> get targets => widget.targets
      .where((t) => _area == null || (t.areaName ?? t.area.label) == _area)
      .toList();

  @override
  Widget build(BuildContext context) {
    final title = mode == TableTargetMode.move ? 'Chuyển bàn' : 'Ghép bàn';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '$title từ ${source.code}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              description ??
                  (mode == TableTargetMode.move
                      ? 'Chỉ hiển thị bàn trống đủ ${source.guestCount} chỗ.'
                      : 'Toàn bộ order của ${source.code} sẽ được ghép vào bàn đích.'),
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 12),
            Text('Khu vực hiện tại: ${source.areaName ?? source.area.label}'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Tất cả khu vực'),
                  selected: _area == null,
                  onSelected: (_) => setState(() => _area = null),
                ),
                for (final area
                    in widget.targets
                        .map((t) => t.areaName ?? t.area.label)
                        .toSet())
                  ChoiceChip(
                    label: Text(area),
                    selected: _area == area,
                    onSelected: (_) => setState(() => _area = area),
                  ),
              ],
            ),
            if (targets.isEmpty)
              const _EmptyTargets()
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: targets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final table = targets[index];
                    return ListTile(
                      onTap: () => Navigator.pop(context, table.code),
                      tileColor: AppColors.surfaceContainerLow,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.outlineVariant),
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primaryFixed,
                        child: Text(
                          table.code,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      title: Text(
                        'Bàn ${table.code} · ${table.areaName ?? table.area.label}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        mode == TableTargetMode.move
                            ? '${table.seatCount} chỗ · Đang trống'
                            : '${table.guestCount}/${table.seatCount} khách · ${table.orders.length} lượt gọi món',
                        style: const TextStyle(fontSize: 10),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTargets extends StatelessWidget {
  const _EmptyTargets();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        children: [
          Icon(Icons.table_restaurant_outlined, color: AppColors.outline),
          SizedBox(height: 7),
          Text(
            'Không có bàn phù hợp',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          Text(
            'Kiểm tra trạng thái và số chỗ của các bàn khác.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
