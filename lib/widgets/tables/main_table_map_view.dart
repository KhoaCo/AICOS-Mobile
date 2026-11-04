import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import 'table_card.dart';
import 'table_screen_header.dart';
import 'takeaway_area_card.dart';

class MainTableMapView extends StatefulWidget {
  const MainTableMapView({
    required this.areas,
    required this.sessions,
    required this.branchName,
    required this.onTable,
    required this.onTakeaway,
    required this.onCreateTakeaway,
    super.key,
  });
  final List<MainTableArea> areas;
  final List<MainTableSession> sessions;
  final String branchName;
  final ValueChanged<MainDiningTable> onTable;
  final VoidCallback onTakeaway, onCreateTakeaway;
  @override
  State<MainTableMapView> createState() => _MainTableMapState();
}

class _MainTableMapState extends State<MainTableMapView> {
  String _query = '';
  String? _areaId, _status;

  String _effectiveStatus(MainDiningTable table) =>
      table.status == 'Available' &&
          widget.sessions.any((session) => session.tableId == table.id)
      ? 'Occupied'
      : table.status;
  @override
  Widget build(BuildContext context) {
    final all = widget.areas.expand((a) => a.tables).toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        TableScreenHeader(
          tableCount: all.length,
          takeawayCount: 0,
          branchName: widget.branchName,
          showTakeaway: false,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Tìm mã bàn',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: const Text('Tất cả khu vực'),
                      selected: _areaId == null,
                      onSelected: (_) => setState(() => _areaId = null),
                    ),
                    for (final area in widget.areas)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text(area.name),
                          selected: _areaId == area.id,
                          onSelected: (_) => setState(() => _areaId = area.id),
                        ),
                      ),
                  ],
                ),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final status in const <String?, String>{
                    null: 'Tất cả',
                    'Available': 'Trống',
                    'Occupied': 'Có khách',
                    'OutOfService': 'Ngừng phục vụ',
                  }.entries)
                    ChoiceChip(
                      label: Text(status.value),
                      selected: _status == status.key,
                      onSelected: (_) => setState(() => _status = status.key),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'MANG VỀ',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 150,
                child: Row(
                  children: [
                    Expanded(
                      child: TakeawayAreaCard(
                        type: TakeawayAreaCardType.orders,
                        countsKnown: false,
                        onPressed: widget.onTakeaway,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TakeawayAreaCard(
                        type: TakeawayAreaCardType.create,
                        onPressed: widget.onCreateTakeaway,
                      ),
                    ),
                  ],
                ),
              ),
              if (all.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Chi nhánh chưa có bàn. Không sử dụng dữ liệu bàn demo.',
                  ),
                ),
              for (final area in widget.areas.where(
                (a) => _areaId == null || a.id == _areaId,
              ))
                _area(area),
            ],
          ),
        ),
      ],
    );
  }

  Widget _area(MainTableArea area) {
    final tables = area.tables
        .where(
          (t) =>
              t.code.toLowerCase().contains(_query) &&
              (_status == null || _effectiveStatus(t) == _status),
        )
        .toList();
    if (tables.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            '${area.name.toUpperCase()} · ${tables.length} bàn',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) => GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: constraints.maxWidth < 300 ? 1 : 2,
              mainAxisExtent: 180,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: tables.length,
            itemBuilder: (_, index) {
              final table = tables[index];
              final session = widget.sessions
                  .where((s) => s.tableId == table.id)
                  .firstOrNull;
              return TableCard(
                table: table.presentation(session: session),
                statusLabel: !table.canOrder ? table.statusLabel : null,
                actionLabel: table.canOrder ? 'Chi tiết' : 'Không nhận đơn',
                actionEnabled: table.canOrder,
                onAction: () => widget.onTable(table),
              );
            },
          ),
        ),
      ],
    );
  }
}
