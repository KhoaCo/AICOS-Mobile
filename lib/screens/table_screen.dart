import 'package:flutter/material.dart';

import '../models/demo_table_repository.dart';
import '../models/table_model.dart';
import '../theme/app_theme.dart';
import 'create_order_screen.dart';
import 'table_detail_screen.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/tables/table_card.dart';
import '../widgets/tables/table_filters.dart';

class TableScreen extends StatefulWidget {
  const TableScreen({super.key});

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  final _repository = DemoTableRepository.instance;
  final _searchController = TextEditingController();

  TableArea? _selectedArea;
  TableStatus? _selectedStatus;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _repository.addListener(_refresh);
  }

  @override
  void dispose() {
    _repository.removeListener(_refresh);
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  List<TableModel> get _filteredTables {
    final normalizedQuery = _query.trim().toUpperCase();
    return _repository.tables.where((table) {
      final matchesQuery =
          normalizedQuery.isEmpty || table.code.contains(normalizedQuery);
      final matchesArea = _selectedArea == null || table.area == _selectedArea;
      final matchesStatus =
          _selectedStatus == null || table.status == _selectedStatus;
      return matchesQuery && matchesArea && matchesStatus;
    }).toList();
  }

  Map<TableArea, int> get _areaCounts => {
    for (final area in TableArea.values)
      area: _repository.tables.where((table) => table.area == area).length,
  };

  Map<TableStatus, int> get _statusCounts => {
    for (final status in TableStatus.values)
      status: _repository.countByStatus(status),
  };

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleTableAction(TableModel table) {
    switch (table.status) {
      case TableStatus.vacant:
        Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => CreateOrderScreen(tableCode: table.code),
          ),
        );
        return;
      case TableStatus.occupied:
        _showTableDetails(table);
        return;
      case TableStatus.cleaning:
        _confirmCleaning(table);
        return;
    }
  }

  void _showTableDetails(TableModel table) {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TableDetailScreen(tableCode: table.code),
      ),
    );
  }

  Future<void> _confirmCleaning(TableModel table) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Xác nhận đã dọn bàn ${table.code}?'),
        content: const Text(
          'Chỉ xác nhận sau khi khách đã rời bàn và bàn đã được dọn sạch.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận dọn xong'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final updated = _repository.markCleaningComplete(table.code);
    _showMessage(
      updated
          ? 'Bàn ${table.code} đã chuyển sang trạng thái Trống.'
          : 'Không thể cập nhật bàn ${table.code} khi phiên khách còn hoạt động.',
    );
  }

  void _selectNavigation(int index) {
    if (index == 0) {
      Navigator.pushReplacementNamed(context, '/home');
    } else if (index != 1) {
      _showMessage(
        '${['Trang chủ', 'Bàn', 'Đơn hàng', 'Thông báo', 'Cá nhân'][index]} chưa có màn hình.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredTables = _filteredTables;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _TableHeader(),
            TableFilters(
              searchController: _searchController,
              selectedArea: _selectedArea,
              selectedStatus: _selectedStatus,
              areaCounts: _areaCounts,
              statusCounts: _statusCounts,
              onSearchChanged: (value) => setState(() => _query = value),
              onAreaChanged: (value) => setState(() => _selectedArea = value),
              onStatusChanged: (value) =>
                  setState(() => _selectedStatus = value),
              onClearSearch: () {
                _searchController.clear();
                setState(() => _query = '');
              },
            ),
            Expanded(
              child: filteredTables.isEmpty
                  ? const _EmptyTables()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
                      child: Column(
                        children: [
                          _TableSummary(repository: _repository),
                          const SizedBox(height: 10),
                          for (final area in TableArea.values)
                            if (filteredTables.any(
                              (table) => table.area == area,
                            ))
                              _AreaSection(
                                area: area,
                                tables: filteredTables
                                    .where((table) => table.area == area)
                                    .toList(),
                                onTableAction: _handleTableAction,
                              ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 1,
        onSelected: _selectNavigation,
      ),
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader();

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
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sơ đồ bàn',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'AICOS Coffee Q.1 · 30 bàn',
                  style: TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: null,
            icon: Icon(
              Icons.notifications_outlined,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.primaryFixed,
            child: Icon(Icons.person, color: AppColors.primary, size: 20),
          ),
          SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _TableSummary extends StatelessWidget {
  const _TableSummary({required this.repository});
  final DemoTableRepository repository;

  @override
  Widget build(BuildContext context) {
    final occupied = repository.tables.where(
      (table) => table.status == TableStatus.occupied,
    );
    final guests = occupied.fold<int>(
      0,
      (sum, table) => sum + table.guestCount,
    );
    return Row(
      children: [
        const Icon(
          Icons.analytics_outlined,
          color: AppColors.primary,
          size: 17,
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: 'Đang phục vụ: ',
              children: [
                TextSpan(
                  text: '${occupied.length} bàn / $guests khách',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ),
        Text(
          'Trống ${repository.countByStatus(TableStatus.vacant)} · Dọn ${repository.countByStatus(TableStatus.cleaning)}',
          style: const TextStyle(color: AppColors.outline, fontSize: 9),
        ),
      ],
    );
  }
}

class _AreaSection extends StatelessWidget {
  const _AreaSection({
    required this.area,
    required this.tables,
    required this.onTableAction,
  });
  final TableArea area;
  final List<TableModel> tables;
  final ValueChanged<TableModel> onTableAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 4,
                  backgroundColor: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${area.label.toUpperCase()} (${area.range})',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${tables.length} bàn',
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tables.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 146,
            ),
            itemBuilder: (context, index) {
              final table = tables[index];
              return TableCard(
                table: table,
                onAction: () => onTableAction(table),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EmptyTables extends StatelessWidget {
  const _EmptyTables();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.surfaceContainer,
              child: Icon(Icons.search_off, color: AppColors.outline, size: 28),
            ),
            SizedBox(height: 10),
            Text(
              'Không tìm thấy bàn phù hợp',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 4),
            Text(
              'Thử tìm S01, L02, B03 hoặc chọn lại bộ lọc.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.outline, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
