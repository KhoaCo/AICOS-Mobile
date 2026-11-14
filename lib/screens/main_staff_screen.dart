import 'package:flutter/material.dart';

import '../controllers/main_staff_controller.dart';
import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../services/main_backend_client.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/home/home_header.dart';
import '../widgets/home/main_home_view.dart';
import '../widgets/notifications/main_notifications_view.dart';
import '../widgets/serving/main_orders_view.dart';
import '../widgets/serving/main_kitchen_sticker_preview.dart';
import '../widgets/serving/operational_refresh_scope.dart';
import '../widgets/tables/main_table_map_view.dart';
import 'create_order_screen.dart';
import 'main_backend_account_screen.dart';
import 'main_order_detail_screen.dart';
import 'main_table_detail_screen.dart';
import 'main_barista_screen.dart';
import 'main_cashier_shift_screen.dart';
import '../repositories/main_cashier_shift_repository.dart';

/// Shared main state; demo screens/repositories are never used by this router.
class MainStaffScreen extends StatefulWidget {
  const MainStaffScreen({
    required this.controller,
    this.initialIndex = 0,
    super.key,
  });
  final MainStaffController controller;
  final int initialIndex;
  @override
  State<MainStaffScreen> createState() => _MainStaffState();
}

class _MainStaffState extends State<MainStaffScreen> {
  late int _index = widget.initialIndex;
  final Set<String> _pendingKitchenTickets = {};
  MainStaffController get _state => widget.controller;
  @override
  void initState() {
    super.initState();
    _state.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _state.initialize(_index),
    );
  }

  @override
  void dispose() {
    _state.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    if (_state.expired) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    } else {
      setState(() {});
    }
  }

  void _select(int index) {
    setState(() => _index = index);
    if (index != 4) _state.load(index);
  }

  Future<String?> _create([MainDiningTable? table]) async {
    if (_state.user?.canOperateCounter != true) {
      _message('Vai trò hiện tại chỉ được theo dõi và xử lý pha chế.');
      return null;
    }
    final branch = _state.branchId;
    if (branch == null) return null;
    String? createdId;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateOrderScreen.main(
          repository: _state.repository,
          branchId: branch,
          table: table,
          onOrderCreated: (order) => createdId = order.id,
        ),
      ),
    );
    if (mounted) await _state.load(_index);
    return createdId;
  }

  Future<void> _table(MainDiningTable table) async {
    final hasSession = _state.sessions.any(
      (session) => session.tableId == table.id,
    );
    if (table.status == 'Available' && !hasSession) {
      await _create(table);
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MainTableDetailScreen(
          table: table,
          repository: _state.repository,
          branchName: _state.branchName,
        ),
      ),
    );
    if (mounted) await _state.load(_index);
  }

  Future<void> _order(MainOrder order) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MainOrderDetailScreen(
          orderId: order.id,
          branchId: _state.branchId!,
          repository: _state.repository,
        ),
      ),
    );
    if (mounted) await _state.load(_index);
  }

  Future<void> _kitchen(MainKitchenTicket ticket, String status) async {
    if (!_pendingKitchenTickets.add(ticket.id)) return;
    try {
      await _confirmKitchen(ticket, status);
    } finally {
      _pendingKitchenTickets.remove(ticket.id);
    }
  }

  Future<void> _confirmKitchen(MainKitchenTicket ticket, String status) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          status == 'Brewing' ? 'Bắt đầu pha chế?' : 'Đã pha chế xong?',
        ),
        content: Text('Cập nhật phiếu ${ticket.code} trên Backend.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await _state.repository.updateKitchen(
        ticket.id,
        status,
        expectedStatus: ticket.status,
        expectedRemakeCount: ticket.remakeCount,
      );
      await _state.load(2);
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (failure) {
      if (failure is MainBackendException && failure.statusCode == 409) {
        await _state.load(2);
      }
      _message(
        failure is AuthenticationException
            ? failure.message
            : 'Chưa cập nhật được phiếu pha chế.',
      );
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nav = AppBottomNavigation(selectedIndex: _index, onSelected: _select);
    if (_index == 4) {
      return MainBackendAccountScreen(
        identity: _state.repository.identity,
        bottomNavigationBar: nav,
        onSignedOut: _state.clear,
      );
    }
    return Scaffold(
      body: OperationalRefreshScope(
        enabled: () =>
            !_state.busy &&
            !_state.expired &&
            _state.user != null &&
            _index < 3 &&
            !(_index == 2 && _state.orders.length > 30),
        onRefresh: () => _state.load(_index),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (_index == 0)
                HomeHeader(
                  onNotifications: () => _select(3),
                  onProfile: () => _select(4),
                  roleLabel: _state.user?.roleLabel ?? 'Nhân viên',
                  staffName: _state.user?.fullName,
                  branchLabel: _state.branchName,
                  notificationCount: 0,
                  showDemoShift: false,
                ),
              if (_state.user?.hasRole('BrandAdmin') == true)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownButtonFormField<String>(
                    initialValue: _state.branchId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Chi nhánh làm việc',
                    ),
                    items: [
                      for (final branch in _state.branches)
                        DropdownMenuItem(
                          value: branch['id'] as String,
                          child: Text(branch['name'] as String),
                        ),
                    ],
                    onChanged: _state.busy
                        ? null
                        : (id) {
                            if (id != null) _state.selectBranch(id, _index);
                          },
                  ),
                ),
              Row(
                children: [
                  if (_state.user?.canPrepare == true)
                    TextButton.icon(
                      onPressed: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              MainBaristaScreen(operations: _state.repository),
                        ),
                      ),
                      icon: const Icon(Icons.local_cafe_outlined),
                      label: const Text('Quầy Barista'),
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Làm mới dữ liệu',
                    onPressed: _state.busy
                        ? null
                        : () => _state.initialize(_index),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              if (_state.busy) const LinearProgressIndicator(),
              if (_state.error != null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _state.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Expanded(
                child: _state.error != null
                    ? const SizedBox.shrink()
                    : _state.branchId == null
                    ? const Center(child: Text('Chưa có chi nhánh phù hợp.'))
                    : _content(),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: nav,
    );
  }

  Widget _content() => switch (_index) {
    0 => MainHomeView(
      areas: _state.areas,
      sessions: _state.sessions,
      canOperateCounter: _state.user?.canOperateCounter == true,
      onCashierShift: _state.branchId == null
          ? null
          : () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => MainCashierShiftScreen(
                  repository: MainCashierShiftRepository(
                    _state.repository.identity,
                    _state.branchId!,
                  ),
                  branchName: _state.branchName,
                ),
              ),
            ),
      onTables: () => _select(1),
      onOrders: () => _select(2),
      onTable: _table,
    ),
    1 => MainTableMapView(
      onCreateTakeawayOrder: () => _create(),
      takeawayOrders: _state.takeawayOrders,
      takeawayError: _state.takeawayError,
      takeawayLoading: _state.busy || _state.takeawayLoading,
      onTakeawayOrder: _order,
      onRetryTakeaway: () => _state.load(1),
      onMoreTakeaway: _state.takeawayHasMore ? _state.loadMoreTakeaway : null,
      takeawaySummary: _state.takeawaySummary,
      branchId: _state.branchId,
      areas: _state.areas,
      sessions: _state.sessions,
      branchName: _state.branchName,
      onTable: _table,
      onCreateTakeaway: () => _create(),
      onTakeaway: () {
        setState(() => _index = 2);
        _state.filterOrders('Takeaway');
      },
    ),
    2 =>
      _state.user == null
          ? const SizedBox.shrink()
          : MainOrdersView(
              orders: _state.orders,
              kitchen: _state.kitchen,
              ordersError: _state.ordersError,
              kitchenError: _state.kitchenError,
              busy: _state.busy,
              onRetry: () => _state.load(2),
              user: _state.user!,
              type: _state.orderType,
              canLoadMore: _state.canLoadMore && !_state.busy,
              onFilter: _state.filterOrders,
              onMore: () => _state.load(2, append: true),
              onView: _order,
              onKitchenStatus: _kitchen,
              onStickers: (ticket) => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MainKitchenStickerPreview(
                    load: () => _state.repository.stickerPreview(ticket.id),
                  ),
                ),
              ),
            ),
    3 => MainNotificationsView(notifications: _state.notifications),
    _ => const SizedBox.shrink(),
  };
}
