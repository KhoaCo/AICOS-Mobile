import 'package:flutter/material.dart';

import '../models/table_model.dart';
import '../models/takeaway_order.dart';
import '../repositories/demo_notification_repository.dart';
import '../repositories/demo_staff_operations_repository.dart';
import '../repositories/demo_takeaway_order_repository.dart';
import '../repositories/api_table_detail_repository.dart';
import '../repositories/staff_operations_repository.dart';
import '../repositories/table_repository.dart';
import '../repositories/demo_session_repository.dart';
import '../services/app_dependencies.dart';
import '../services/authenticated_api_client.dart';
import 'create_order_screen.dart';
import 'table_detail_screen.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/tables/table_area_section.dart';
import '../widgets/tables/table_empty_state.dart';
import '../widgets/tables/table_filters.dart';
import '../widgets/tables/table_load_state.dart';
import '../widgets/tables/table_screen_header.dart';
import '../widgets/tables/table_summary.dart';
import '../widgets/tables/takeaway_order_detail_sheet.dart';
import '../widgets/tables/takeaway_sections.dart';

class TableScreen extends StatefulWidget {
  const TableScreen({
    this.initialStatus,
    this.initialOperationalStatus,
    this.tableRepository,
    this.operations,
    super.key,
  });

  final TableStatus? initialStatus;
  final TableOperationalStatus? initialOperationalStatus;
  final TableMapRepository? tableRepository;
  final StaffOperationsRepository? operations;

  @override
  State<TableScreen> createState() => _TableScreenState();
}

class _TableScreenState extends State<TableScreen> {
  late final TableMapRepository _repository;
  late final StaffOperationsRepository _operations;
  final _takeawayRepository = DemoTakeawayOrderRepository.instance;
  final _searchController = TextEditingController();

  TableArea? _selectedArea;
  TableStatus? _selectedStatus;
  TableOperationalStatus? _selectedOperationalStatus;
  bool _takeawaySelected = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _repository = widget.tableRepository ?? AppDependencies.tables;
    _operations = widget.operations ?? DemoStaffOperationsRepository.instance;
    _selectedStatus = widget.initialStatus;
    _selectedOperationalStatus = widget.initialOperationalStatus;
    _repository.addListener(_refresh);
    _operations.addListener(_refresh);
    _takeawayRepository.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTables());
  }

  @override
  void dispose() {
    _repository.removeListener(_refresh);
    _operations.removeListener(_refresh);
    _takeawayRepository.removeListener(_refresh);
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  bool get _supportsOrderWorkflows => _repository is TableRepository;

  Future<void> _loadTables() async {
    try {
      await _repository.refresh();
    } on SessionExpiredException {
      _handleExpiredSession();
    }
  }

  void _handleExpiredSession() {
    DemoSessionRepository.instance.clear();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
  }

  List<TableModel> get _filteredTables {
    final normalizedQuery = _query.trim().toUpperCase();
    return _repository.tables.where((table) {
      final matchesQuery =
          normalizedQuery.isEmpty || table.code.contains(normalizedQuery);
      final matchesArea = _selectedArea == null || table.area == _selectedArea;
      final matchesStatus =
          _selectedStatus == null || table.status == _selectedStatus;
      final matchesOperationalStatus =
          _selectedOperationalStatus == null ||
          _operations.operationalStatusFor(table) == _selectedOperationalStatus;
      return matchesQuery &&
          matchesArea &&
          matchesStatus &&
          matchesOperationalStatus;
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

  Map<TableOperationalStatus, int> get _operationalStatusCounts => {
    for (final status in TableOperationalStatus.values)
      status: _repository.tables
          .where((table) => _operations.operationalStatusFor(table) == status)
          .length,
  };

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleTableAction(TableModel table) {
    if (!_supportsOrderWorkflows && table.status != TableStatus.cleaning) {
      if (table.status == TableStatus.vacant) {
        Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => CreateOrderScreen(
              tableCode: table.code,
              initialTable: table,
              orderRepository: AppDependencies.orders,
            ),
          ),
        );
        return;
      }
      _showTableDetails(table);
      return;
    }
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
        builder: (_) => TableDetailScreen(
          tableCode: table.code,
          repository: _supportsOrderWorkflows
              ? null
              : ApiTableDetailRepository(
                  initialTable: table,
                  client: AppDependencies.apiClient,
                ),
        ),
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
      _selectedOperationalStatus = null;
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
    try {
      final updated = await _repository.markCleaningComplete(table.code);
      if (!mounted) return;
      _showMessage(
        updated
            ? 'Bàn ${table.code} đã chuyển sang trạng thái Trống.'
            : 'Không thể cập nhật bàn ${table.code} khi phiên khách còn hoạt động.',
      );
    } on SessionExpiredException {
      _handleExpiredSession();
    } on ApiRequestException catch (error) {
      if (mounted) _showMessage(error.message);
    }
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
            TableScreenHeader(
              tableCount: _repository.tables.length,
              takeawayCount: _takeawayRepository.orders.length,
              showTakeaway: _supportsOrderWorkflows,
            ),
            TableFilters(
              searchController: _searchController,
              selectedArea: _selectedArea,
              selectedStatus: _selectedStatus,
              selectedOperationalStatus: _selectedOperationalStatus,
              areaCounts: _areaCounts,
              statusCounts: _statusCounts,
              operationalStatusCounts: _operationalStatusCounts,
              takeawayCount: _takeawayRepository.orders.length,
              takeawaySelected: _takeawaySelected,
              showTakeaway: _supportsOrderWorkflows,
              onSearchChanged: (value) => setState(() => _query = value),
              onAreaChanged: (value) => setState(() {
                _takeawaySelected = false;
                _selectedArea = value;
              }),
              onTakeawaySelected: () => setState(() {
                _takeawaySelected = true;
                _selectedArea = null;
                _selectedStatus = null;
                _selectedOperationalStatus = null;
              }),
              onStatusChanged: (value) => setState(() {
                _selectedStatus = value;
                if (value != TableStatus.occupied) {
                  _selectedOperationalStatus = null;
                }
              }),
              onOperationalStatusChanged: (value) => setState(() {
                _selectedOperationalStatus = value;
                if (value != null) _selectedStatus = TableStatus.occupied;
              }),
              onClearSearch: () {
                _searchController.clear();
                setState(() => _query = '');
              },
            ),
            Expanded(
              child: _repository.isLoading && _repository.tables.isEmpty
                  ? const TableLoadingState()
                  : _repository.loadError != null && _repository.tables.isEmpty
                  ? TableLoadErrorState(
                      message: _repository.loadError!,
                      onRetry: _loadTables,
                    )
                  : (_takeawaySelected
                        ? filteredTakeawayOrders.isEmpty
                        : filteredTables.isEmpty)
                  ? TableEmptyState(takeaway: _takeawaySelected)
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
                            TakeawayOrderSection(
                              orders: filteredTakeawayOrders,
                              onView: _showTakeawayDetails,
                              onCreate: _createTakeawayOrder,
                            )
                          else ...[
                            TableSummary(repository: _repository),
                            const SizedBox(height: 10),
                            if (_supportsOrderWorkflows &&
                                _selectedArea == null &&
                                _selectedStatus == null &&
                                _selectedOperationalStatus == null &&
                                _query.trim().isEmpty)
                              TakeawayAreaSection(
                                orders: _takeawayRepository.orders,
                                onView: _openTakeawayArea,
                                onCreate: _createTakeawayOrder,
                              ),
                            for (final area in TableArea.values)
                              if (filteredTables.any(
                                (table) => table.area == area,
                              ))
                                TableAreaSection(
                                  area: area,
                                  tables: filteredTables
                                      .where((table) => table.area == area)
                                      .toList(),
                                  onTableAction: _handleTableAction,
                                  operationalStatusFor:
                                      _operations.operationalStatusFor,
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
      floatingActionButton: _takeawaySelected && _supportsOrderWorkflows
          ? FloatingActionButton.extended(
              onPressed: _createTakeawayOrder,
              icon: const Icon(Icons.add),
              label: const Text('Tạo đơn mang về'),
            )
          : null,
    );
  }
}
