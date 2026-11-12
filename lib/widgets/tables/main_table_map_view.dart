import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../models/main_takeaway_summary.dart';
import '../../models/table_model.dart';
import 'main_table_filters.dart';
import 'table_area_section.dart';
import 'table_card.dart';
import 'table_empty_state.dart';
import 'table_screen_header.dart';
import 'table_summary.dart';
import 'takeaway_sections.dart';

/// Demo presentation widgets with branch-scoped API data, never Demo mutations.
class MainTableMapView extends StatefulWidget {
  const MainTableMapView({
    required this.areas,
    required this.sessions,
    required this.branchName,
    required this.onTable,
    required this.onTakeaway,
    required this.onCreateTakeaway,
    this.branchId,
    this.takeawaySummary,
    super.key,
  });
  final List<MainTableArea> areas;
  final List<MainTableSession> sessions;
  final String branchName;
  final String? branchId;
  final MainTakeawaySummary? takeawaySummary;
  final ValueChanged<MainDiningTable> onTable;
  final VoidCallback onTakeaway, onCreateTakeaway;
  @override
  State<MainTableMapView> createState() => _MainTableMapState();
}

class _MainTableMapState extends State<MainTableMapView> {
  final _search = TextEditingController();
  String _query = '';
  String? _areaId, _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MainTableMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.branchId != widget.branchId ||
        oldWidget.branchName != widget.branchName) {
      _query = '';
      _search.clear();
      _areaId = null;
      _status = null;
    } else if (_areaId != null && !widget.areas.any((a) => a.id == _areaId)) {
      _areaId = null;
    }
  }

  String _effectiveStatus(MainDiningTable table) =>
      table.status == 'Available' &&
          widget.sessions.any((s) => s.tableId == table.id)
      ? 'Occupied'
      : table.status;

  @override
  Widget build(BuildContext context) {
    final all = widget.areas.expand((a) => a.tables).toList();
    final counts = <String, int>{};
    for (final table in all) {
      final status = _effectiveStatus(table);
      counts[status] = (counts[status] ?? 0) + 1;
    }
    final filteredAreas = widget.areas.where(
      (a) => _areaId == null || a.id == _areaId,
    );
    final visible = {
      for (final area in filteredAreas)
        area: area.tables
            .where(
              (t) =>
                  t.code.toLowerCase().contains(_query) &&
                  (_status == null || _effectiveStatus(t) == _status),
            )
            .toList(),
    };
    final hasResults = visible.values.any((tables) => tables.isNotEmpty);
    return Column(
      children: [
        TableScreenHeader(
          tableCount: all.length,
          takeawayCount: widget.takeawaySummary?.activeOrders ?? 0,
          branchName: widget.branchName,
          showTakeaway: widget.takeawaySummary != null,
        ),
        MainTableFilters(
          searchController: _search,
          areas: widget.areas,
          areaId: _areaId,
          status: _status,
          counts: counts,
          onSearch: (value) =>
              setState(() => _query = value.trim().toLowerCase()),
          onArea: (id) => setState(() => _areaId = id),
          onStatus: (status) => setState(() => _status = status),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
            children: [
              TableSummaryLine(
                occupied: counts['Occupied'] ?? 0,
                available: counts['Available'] ?? 0,
                other: counts['OutOfService'] ?? 0,
                otherLabel: 'Ngừng phục vụ',
              ),
              const SizedBox(height: 10),
              if (_areaId == null && _status == null && _query.isEmpty)
                TakeawayAreaSection(
                  orders: const [],
                  countsKnown: widget.takeawaySummary?.readyOrdersKnown == true,
                  orderCount: widget.takeawaySummary?.activeOrders,
                  readyCount: widget.takeawaySummary?.readyOrders,
                  onView: widget.onTakeaway,
                  onCreate: widget.onCreateTakeaway,
                ),
              if (all.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('Chi nhánh chưa có bàn.'),
                )
              else if (!hasResults)
                const TableEmptyState(),
              for (final entry in visible.entries)
                if (entry.value.isNotEmpty) _area(entry.value),
            ],
          ),
        ),
      ],
    );
  }

  Widget _area(List<MainDiningTable> tables) {
    final byId = {for (final table in tables) table.id: table};
    final presentations = tables
        .map(
          (t) => t.presentation(
            session: widget.sessions
                .where((s) => s.tableId == t.id)
                .firstOrNull,
          ),
        )
        .toList();
    return TableAreaSection(
      area: TableArea.groundFloor,
      tables: presentations,
      showRange: false,
      hasOperationalBadges: false,
      operationalStatusFor: (_) => null,
      onTableAction: (table) => widget.onTable(byId[table.id]!),
      cardBuilder: (presentation) {
        final table = byId[presentation.id]!;
        return TableCard(
          compact: true,
          table: presentation,
          statusLabel: !table.canOrder ? table.statusLabel : null,
          actionLabel: table.canOrder ? 'Chi tiết' : 'Không nhận đơn',
          actionEnabled: table.canOrder,
          onAction: () => widget.onTable(table),
        );
      },
    );
  }
}
