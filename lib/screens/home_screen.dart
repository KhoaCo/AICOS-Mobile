import 'package:flutter/material.dart';

import '../models/home_dashboard_data.dart';
import '../models/qr_order_request.dart';
import '../models/staff_session.dart';
import '../models/table_model.dart';
import '../repositories/demo_session_repository.dart';
import '../repositories/demo_staff_operations_repository.dart';
import '../repositories/staff_operations_repository.dart';
import '../services/authenticated_api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/home/bar_orders_section.dart';
import '../widgets/home/bar_order_card.dart';
import '../widgets/home/dashboard_queue_sheet.dart';
import '../widgets/home/dashboard_load_state.dart';
import '../widgets/home/home_header.dart';
import '../widgets/home/operations_section.dart';
import '../widgets/home/order_detail_sheet.dart';
import '../widgets/home/pending_payments_sheet.dart';
import '../widgets/home/quick_actions_section.dart';
import '../widgets/home/qr_order_detail_sheet.dart';
import '../widgets/home/qr_orders_section.dart';
import '../widgets/home/ready_order_card.dart';
import '../widgets/home/support_requests_section.dart';
import 'orders_screen.dart';
import 'table_detail_screen.dart';
import 'table_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({this.operations, super.key});

  final StaffOperationsRepository? operations;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final StaffOperationsRepository _operations;

  StaffRole get _role =>
      DemoSessionRepository.instance.session?.role ?? StaffRole.waiter;

  @override
  void initState() {
    super.initState();
    _operations = widget.operations ?? DemoStaffOperationsRepository.instance;
    _operations.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOperations());
  }

  @override
  void dispose() {
    _operations.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  Future<void> _loadOperations() async {
    try {
      await _operations.refresh();
    } on SessionExpiredException {
      DemoSessionRepository.instance.clear();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  void _acceptRequest(int index) {
    final requests = _operations.supportRequests;
    if (index < 0 || index >= requests.length) return;
    final request = requests[index];
    if (_operations.acceptSupportRequest(index)) {
      _showMessage('Đã tiếp nhận yêu cầu tại bàn ${request.tableCode}.');
    }
  }

  void _acceptQrOrder(int index) {
    final orders = _operations.qrOrders;
    if (index < 0 || index >= orders.length) return;
    final order = orders[index];
    if (_operations.acceptQrOrder(order.code)) {
      _showMessage(
        'Đã tiếp nhận ${order.code} tại bàn ${order.tableCode}. Đơn chưa tự chuyển trạng thái Bar.',
      );
    }
  }

  void _showQrOrder(QrOrderRequest order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => QrOrderDetailSheet(order: order),
    );
  }

  void _showAllQrOrders() {
    final orders = _operations.qrOrders;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: .82,
        child: DashboardQueueSheet(
          title: 'Tất cả đơn QR',
          itemCount: orders.length,
          itemBuilder: (sheetContext, index) {
            final order = orders[index];
            return QrOrderCard(
              order: order,
              onView: () {
                Navigator.pop(sheetContext);
                _showQrOrder(order);
              },
              onAccept: () {
                Navigator.pop(sheetContext);
                _acceptQrOrder(index);
              },
            );
          },
        ),
      ),
    );
  }

  void _showAllSupportRequests() {
    final requests = _operations.supportRequests;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: .82,
        child: DashboardQueueSheet(
          title: 'Tất cả yêu cầu',
          itemCount: requests.length,
          itemBuilder: (sheetContext, index) {
            final request = requests[index];
            return SupportRequestCard(
              request: request,
              onPressed: () {
                Navigator.pop(sheetContext);
                if (request.type == SupportRequestType.service) {
                  _acceptRequest(index);
                } else {
                  Navigator.pushReplacementNamed(context, '/tables');
                }
              },
            );
          },
        ),
      ),
    );
  }

  void _showUnavailable([String? feature]) {
    _showMessage(
      '${feature ?? 'Tính năng này'} chưa có màn hình trong project.',
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  ReadyOrder? get _readyOrder {
    final readyTasks = _operations.readyItems;
    if (readyTasks.isEmpty) return null;
    final task = readyTasks.first;
    final table = _operations.findTableByCode(task.tableCode);
    final order = table?.orders
        .where((item) => item.code == task.orderCode)
        .firstOrNull;
    return ReadyOrder(
      tableCode: task.tableCode,
      orderCode: task.orderCode,
      itemName: task.item.name,
      quantity: task.item.quantity,
      note: task.item.note ?? 'Không có ghi chú',
      pickupLocation: 'Quầy Bar',
      billPrinted: order?.bill?.printStatus == BillPrintStatus.succeeded,
      paymentStatus:
          order?.bill?.paymentStatus.label ?? PaymentStatus.unpaid.label,
      total: task.item.totalPrice,
    );
  }

  void _showReadyOrder(ReadyOrder order) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => ReadyOrderDetailSheet(order: order),
    );
  }

  void _showBarOrder(BarOrder order) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => BarOrderDetailSheet(order: order),
    );
  }

  void _showAllBarOrders() {
    final orders = _operations.barOrders;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: .82,
        child: DashboardQueueSheet(
          title: 'Order đang xử lý tại Bar',
          itemCount: orders.length,
          itemBuilder: (sheetContext, index) => BarOrderCard(
            order: orders[index],
            onPressed: () {
              Navigator.pop(sheetContext);
              _showBarOrder(orders[index]);
            },
          ),
        ),
      ),
    );
  }

  void _openFilteredTables(TableStatus status) {
    Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/tables'),
        builder: (_) => TableScreen(initialStatus: status),
      ),
    );
  }

  void _openReadyOrders() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/orders'),
        builder: (_) =>
            const OrdersScreen(initialStatus: OrderItemStatus.ready),
      ),
    );
  }

  void _showPendingPayments() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: .82,
        child: PendingPaymentsSheet(
          tables: _operations.pendingPaymentTables,
          onSelected: (table) {
            Navigator.pop(sheetContext);
            Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => TableDetailScreen(tableCode: table.code),
              ),
            );
          },
        ),
      ),
    );
  }

  void _selectNavigation(int index) {
    if (index == 0) return;
    if (index == 1) {
      Navigator.pushReplacementNamed(context, '/tables');
      return;
    }
    if (index == 2) {
      Navigator.pushReplacementNamed(context, '/orders');
      return;
    }
    if (index == 3) {
      Navigator.pushReplacementNamed(context, '/notifications');
      return;
    }
    if (index == 4) {
      Navigator.pushReplacementNamed(context, '/profile');
    }
  }

  void _handleQuickAction(String action) {
    if (action == 'Tạo đơn mới') {
      _openFilteredTables(TableStatus.vacant);
      return;
    }
    if (action == 'Sơ đồ bàn') {
      Navigator.pushReplacementNamed(context, '/tables');
      return;
    }
    if (action == 'Món cần phục vụ') {
      _openReadyOrders();
      return;
    }
    if (action == 'Bill chờ thanh toán') {
      _showPendingPayments();
      return;
    }
    if (action == 'Đổi / Gộp bàn') {
      _openFilteredTables(TableStatus.occupied);
      return;
    }
    _showUnavailable(action);
  }

  @override
  Widget build(BuildContext context) {
    final readyOrder = _readyOrder;
    final readyTasks = _operations.readyItems;
    final qrOrders = _operations.qrOrders;
    final supportRequests = _operations.supportRequests;
    final barOrders = _operations.barOrders;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            HomeHeader(
              onNotifications: () =>
                  Navigator.pushReplacementNamed(context, '/notifications'),
              onProfile: () =>
                  Navigator.pushReplacementNamed(context, '/profile'),
              roleLabel: _role.label,
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('home-dashboard-scroll'),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DashboardLoadState(
                      isLoading: _operations.isLoading,
                      error: _operations.loadError,
                      onRetry: _loadOperations,
                    ),
                    if (_operations.isLoading || _operations.loadError != null)
                      const SizedBox(height: 12),
                    if (readyOrder != null) ...[
                      ReadyOrderCard(
                        order: readyOrder,
                        onViewDetails: () => _showReadyOrder(readyOrder),
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (_operations.supportsQrOrders) ...[
                      QrOrdersSection(
                        orders: qrOrders,
                        onView: _showQrOrder,
                        onAccept: _acceptQrOrder,
                        onViewAll: _showAllQrOrders,
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (_operations.supportsSupportRequests) ...[
                      SupportRequestsSection(
                        requests: supportRequests,
                        onAccept: _acceptRequest,
                        onChangeTable: (_) =>
                            Navigator.pushReplacementNamed(context, '/tables'),
                        onViewAll: _showAllSupportRequests,
                      ),
                      const SizedBox(height: 20),
                    ],
                    QuickActionsSection(
                      canManagePayments:
                          _role == StaffRole.cashier &&
                          _operations.supportsPaymentQueue,
                      showQueueAction:
                          _operations.supportsPaymentQueue ||
                          _operations.supportsReadyItems,
                      showTableOperations: _operations.supportsTableOperations,
                      onAction: _handleQuickAction,
                    ),
                    const SizedBox(height: 20),
                    BarOrdersSection(
                      orders: barOrders.take(2).toList(),
                      totalCount: barOrders.length,
                      onView: _showBarOrder,
                      onViewAll: _showAllBarOrders,
                    ),
                    const SizedBox(height: 12),
                    OperationsSection(
                      pendingSupportCount: _operations.pendingSupportCount,
                      completedItemCount: readyTasks.fold(
                        0,
                        (sum, task) => sum + task.item.quantity,
                      ),
                      completedOrderCount: readyTasks
                          .map((task) => task.orderCode)
                          .toSet()
                          .length,
                      newGuestTableCount: _operations.newGuestTableCount,
                      occupiedTableCount: _operations.occupiedTableCount,
                      totalTableCount: _operations.totalTableCount,
                      showSupportMetrics: _operations.supportsSupportRequests,
                      showReadyMetrics: _operations.supportsReadyItems,
                    ),
                    const SizedBox(height: 20),
                    _ShiftNote(role: _role),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 0,
        notificationCount: _operations.unreadNotificationCount,
        onSelected: _selectNavigation,
      ),
    );
  }
}

class _ShiftNote extends StatelessWidget {
  const _ShiftNote({required this.role});

  final StaffRole role;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: .5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.secondaryFixed,
            child: Icon(
              Icons.tips_and_updates_outlined,
              color: AppColors.secondary,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role == StaffRole.cashier
                      ? 'LƯU Ý THU NGÂN CA CHIỀU'
                      : 'LƯU Ý PHỤC VỤ CA CHIỀU',
                  style: const TextStyle(
                    color: AppColors.secondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  role == StaffRole.cashier
                      ? 'Kiểm tra các bill chờ thanh toán, tình trạng máy in và đối chiếu tiền mặt trước khi bàn giao ca.'
                      : 'Ưu tiên nhận món đã sẵn sàng, phục vụ đúng bàn và theo dõi các yêu cầu đang chờ.',
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
