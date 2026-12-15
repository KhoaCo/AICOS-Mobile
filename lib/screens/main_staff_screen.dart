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
import '../controllers/cashier_dashboard_controller.dart';
import '../repositories/main_cashier_dashboard_repository.dart';
import '../models/cashier_dashboard_data.dart';
import '../navigation/order_session_bill_navigation.dart';
import '../widgets/cashier/cashier_home_dashboard.dart';
import '../widgets/cashier/cashier_pending_bills.dart';
import 'cashier_overview_screen.dart';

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
  CashierDashboardController? _dashboard;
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
    _dashboard?.dispose();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    if (_state.expired) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    } else {
      final branch = _state.branchId;
      if (_state.user?.canOperateCounter == true &&
          branch != null &&
          (_dashboard == null ||
              _dashboard!.repository.branchId != branch ||
              _dashboard!.repository.actor != _state.user!.id)) {
        _dashboard?.dispose();
        _dashboard = CashierDashboardController(
          MainCashierDashboardRepository(_state.repository, branch),
          onExpired: () {
            if (mounted) {
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (_) => false,
              );
            }
          },
        );
        _dashboard!.load();
      }
      setState(() {});
    }
  }

  void _select(int index) {
    setState(() => _index = index);
    if (_dashboard != null && {0, 2}.contains(index)) _dashboard!.load();
    if (index != 4 && !(_dashboard != null && {2, 3}.contains(index))) {
      _state.load(index);
    }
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
    if (mounted) await _dashboard?.load();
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
    if (mounted) await _dashboard?.load();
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
        content: Text('Cập nhật phiếu ${ticket.code} trên hệ thống.'),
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
    final independentCashier = _dashboard != null && {0, 2, 3}.contains(_index);
    final nav = AppBottomNavigation(
      selectedIndex: _index,
      onSelected: _select,
      cashierMode: _dashboard != null,
    );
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
            _dashboard?.busy != true &&
            !_state.expired &&
            _state.user != null &&
            _index < 3 &&
            !(_index == 2 && _state.orders.length > 30),
        onRefresh: () => _dashboard != null && {0, 2}.contains(_index)
            ? _dashboard!.load()
            : _state.load(_index),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (_index == 0 && _dashboard == null)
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
              if (_dashboard == null || _state.user?.canPrepare == true)
                Row(
                  children: [
                    if (_state.user?.canPrepare == true)
                      TextButton.icon(
                        onPressed: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MainBaristaScreen(
                              operations: _state.repository,
                            ),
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
              if (_state.error != null && !independentCashier)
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
                child: _state.error != null && !independentCashier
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

  Future<void> _dashboardBill(CashierPendingBill entry) async {
    try {
      await openDashboardSessionBill(context, entry, _state.repository);
    } catch (e) {
      _message(
        e is AuthenticationException
            ? e.message
            : 'Chưa mở được Bill đúng phiên. Vui lòng thử lại.',
      );
    }
    if (mounted) await _dashboard?.load();
  }

  Future<void> _overview() async {
    final dashboard = _dashboard;
    if (dashboard == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CashierOverviewScreen(
          controller: dashboard,
          branch: _state.branchName,
        ),
      ),
    );
  }

  Future<void> _operationalOrders({String? type}) async {
    await _state.filterOrders(type);
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(
              type == 'Takeaway' ? 'Đơn mang về' : 'Đơn hàng & Phục vụ',
            ),
          ),
          body: AnimatedBuilder(
            animation: _state,
            builder: (_, _) => _ordersView(),
          ),
        ),
      ),
    );
    if (mounted) await _dashboard?.load();
  }

  Future<void> _notifications() async {
    try {
      final data = await _state.repository.notifications();
      if (mounted) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Thông báo')),
              body: MainNotificationsView(
                notifications: jsonObjects(data['items']),
              ),
            ),
          ),
        );
      }
    } catch (_) {
      _message('Chưa tải được thông báo. Vui lòng thử lại.');
    }
  }

  Widget _content() {
    final dashboard = _dashboard;
    if (dashboard != null && _state.user != null) {
      if (_index == 0) {
        return CashierHomeDashboard(
          controller: dashboard,
          user: _state.user!,
          branch: _state.branchName,
          onShift: () => _select(3),
          onTables: () => _select(1),
          onTakeaway: () => _operationalOrders(type: 'Takeaway'),
          onOverview: _overview,
          onBills: () => _select(2),
          onBill: _dashboardBill,
          onNotifications: _notifications,
          onProfile: () => _select(4),
        );
      }
      if (_index == 3) {
        return MainCashierShiftScreen(
          key: ValueKey(dashboard.repository.branchId),
          repository: dashboard.repository.shifts,
          branchName: _state.branchName,
        );
      }
      if (_index == 2) {
        return AnimatedBuilder(
          animation: dashboard,
          builder: (_, _) => RefreshIndicator(
            onRefresh: dashboard.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Hóa đơn · ${_state.branchName}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                TextButton.icon(
                  onPressed: () => _operationalOrders(),
                  icon: const Icon(Icons.room_service_outlined),
                  label: const Text('Đơn hàng & Phục vụ'),
                ),
                CashierPendingBills(
                  bills: dashboard.bills,
                  checkedSessions: dashboard.checkedSessions,
                  onBill: _dashboardBill,
                  error: dashboard.billsError,
                  loading: dashboard.busy || dashboard.loadingMore,
                  onMore: dashboard.hasMore ? dashboard.more : null,
                ),
                TextButton(
                  onPressed: () => _operationalOrders(type: 'Takeaway'),
                  child: const Text('Xem đơn mang về'),
                ),
                OutlinedButton(
                  onPressed: dashboard.busy ? null : dashboard.load,
                  child: const Text('Tải lại Bill'),
                ),
              ],
            ),
          ),
        );
      }
    }
    return switch (_index) {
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
          if (_dashboard != null) {
            _operationalOrders(type: 'Takeaway');
            return;
          }
          setState(() => _index = 2);
          _state.filterOrders('Takeaway');
        },
      ),
      2 => _state.user == null ? const SizedBox.shrink() : _ordersView(),
      3 => MainNotificationsView(notifications: _state.notifications),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _ordersView() => MainOrdersView(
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
  );
}
