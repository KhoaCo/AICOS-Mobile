import 'package:flutter/material.dart';

import '../models/demo_table_repository.dart';
import '../models/table_model.dart';
import '../models/takeaway_order.dart';
import '../repositories/demo_notification_repository.dart';
import '../repositories/demo_takeaway_order_repository.dart';
import '../theme/app_theme.dart';
import 'create_order_screen.dart';
import 'table_detail_screen.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/tables/table_card.dart';
import '../widgets/tables/table_filters.dart';
import '../widgets/tables/takeaway_area_card.dart';
import '../widgets/tables/takeaway_order_card.dart';
import '../widgets/tables/takeaway_order_detail_sheet.dart';

class TableScreen extends StatefulWidget {
  const TableScreen({this.initialStatus, super.key});

  final TableStatus? initialStatus;

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  final _repository = DemoTableRepository.instance;
  final _takeawayRepository = DemoTakeawayOrderRepository.instance;
  final _searchController = TextEditingController();

  TableArea? _selectedArea;
  TableStatus? _selectedStatus;
  bool _takeawaySelected = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.initialStatus;
    _repository.addListener(_refresh);
    _takeawayRepository.addListener(_refresh);
  }

  @override
  void dispose() {
    _repository.removeListener(_refresh);
    _takeawayRepository.removeListener(_refresh);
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

  List<TakeawayOrder> get _filteredTakeawayOrders {
    final query = _query.trim().toLowerCase();
    return _takeawayRepository.orders.where((order) {
      return query.isEmpty ||
          order.code.toLowerCase().contains(query) ||
          order.customerName.toLowerCase().contains(query) ||
          order.pickupCode.toLowerCase().contains(query);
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

  void _showTakeawayDetails(TakeawayOrder order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => TakeawayOrderDetailSheet(order: order),
    );
  }

  void _createTakeawayOrder() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const CreateOrderScreen.takeaway()),
    );
  }

  void _openTakeawayArea() {
    _searchController.clear();
    setState(() {
      _takeawaySelected = true;
      _selectedArea = null;
      _selectedStatus = null;
      _query = '';
    });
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
    } else if (index == 2) {
      Navigator.pushReplacementNamed(context, '/orders');
    } else if (index == 3) {
      Navigator.pushReplacementNamed(context, '/notifications');
    } else if (index == 4) {
      Navigator.pushReplacementNamed(context, '/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredTables = _filteredTables;
    final filteredTakeawayOrders = _filteredTakeawayOrders;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TableHeader(takeawayCount: _takeawayRepository.orders.length),
            TableFilters(
              searchController: _searchController,
              selectedArea: _selectedArea,
              selectedStatus: _selectedStatus,
              areaCounts: _areaCounts,
              statusCounts: _statusCounts,
              takeawayCount: _takeawayRepository.orders.length,
              takeawaySelected: _takeawaySelected,
              onSearchChanged: (value) => setState(() => _query = value),
              onAreaChanged: (value) => setState(() {
                _takeawaySelected = false;
                _selectedArea = value;
              }),
              onTakeawaySelected: () => setState(() {
                _takeawaySelected = true;
                _selectedArea = null;
                _selectedStatus = null;
              }),
              onStatusChanged: (value) =>
                  setState(() => _selectedStatus = value),
              onClearSearch: () {
                _searchController.clear();
                setState(() => _query = '');
              },
            ),
            Expanded(
              child:
                  (_takeawaySelected
                      ? filteredTakeawayOrders.isEmpty
                      : filteredTables.isEmpty)
                  ? _EmptyTables(takeaway: _takeawaySelected)
                  : SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        10,
                        16,
                        _takeawaySelected ? 90 : 22,
                      ),
                      child: Column(
                        children: [
                          if (_takeawaySelected)
                            _TakeawaySection(
                              orders: filteredTakeawayOrders,
                              onView: _showTakeawayDetails,
                              onCreate: _createTakeawayOrder,
                            )
                          else ...[
                            _TableSummary(repository: _repository),
                            const SizedBox(height: 10),
                            if (_selectedArea == null &&
                                _selectedStatus == null &&
                                _query.trim().isEmpty)
                              _TakeawayAreaSection(
                                orders: _takeawayRepository.orders,
                                onView: _openTakeawayArea,
                                onCreate: _createTakeawayOrder,
                              ),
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
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 1,
        notificationCount: DemoNotificationRepository.instance.unreadCount,
        onSelected: _selectNavigation,
      ),
      floatingActionButton: _takeawaySelected
          ? FloatingActionButton.extended(
              onPressed: _createTakeawayOrder,
              icon: const Icon(Icons.add),
              label: const Text('Tạo đơn mang về'),
            )
          : null,
    );
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader({required this.takeawayCount});

  final int takeawayCount;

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
                  'AICOS Coffee Q.1 · 30 bàn · $takeawayCount đơn mang về',
                  style: const TextStyle(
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

class _TakeawayAreaSection extends StatelessWidget {
  const _TakeawayAreaSection({
    required this.orders,
    required this.onView,
    required this.onCreate,
  });

  final List<TakeawayOrder> orders;
  final VoidCallback onView;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final readyCount = orders
        .where((order) => order.barStatus == BarOrderStatus.completed)
        .length;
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
                const Expanded(
                  child: Text(
                    'MANG VỀ (NHẬN TẠI QUẦY)',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${orders.length} đơn',
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 146,
            children: [
              TakeawayAreaCard(
                type: TakeawayAreaCardType.orders,
                orderCount: orders.length,
                readyCount: readyCount,
                onPressed: onView,
              ),
              TakeawayAreaCard(
                type: TakeawayAreaCardType.create,
                onPressed: onCreate,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TakeawaySection extends StatelessWidget {
  const _TakeawaySection({
    required this.orders,
    required this.onView,
    required this.onCreate,
  });

  final List<TakeawayOrder> orders;
  final ValueChanged<TakeawayOrder> onView;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final readyCount = orders
        .where((order) => order.barStatus == BarOrderStatus.completed)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add_shopping_cart_outlined, size: 18),
            label: const Text('Tạo đơn mang về · Nhận tại quầy'),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(
              Icons.takeout_dining_outlined,
              color: AppColors.primary,
              size: 19,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'ĐƠN MANG VỀ',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${orders.length} đơn · $readyCount sẵn sàng',
              style: const TextStyle(color: AppColors.outline, fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 9),
        for (var index = 0; index < orders.length; index++) ...[
          if (index > 0) const SizedBox(height: 9),
          TakeawayOrderCard(
            order: orders[index],
            onView: () => onView(orders[index]),
          ),
        ],
      ],
    );
  }
}

class _EmptyTables extends StatelessWidget {
  const _EmptyTables({this.takeaway = false});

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
