import 'package:flutter/material.dart';

import '../models/demo_table_repository.dart';
import '../models/home_dashboard_data.dart';
import '../models/qr_order_request.dart';
import '../models/staff_session.dart';
import '../models/table_model.dart';
import '../repositories/demo_serving_repository.dart';
import '../repositories/demo_notification_repository.dart';
import '../repositories/demo_session_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/home/bar_orders_section.dart';
import '../widgets/home/dashboard_queue_sheet.dart';
import '../widgets/home/home_header.dart';
import '../widgets/home/operations_section.dart';
import '../widgets/home/order_detail_sheet.dart';
import '../widgets/home/quick_actions_section.dart';
import '../widgets/home/qr_order_detail_sheet.dart';
import '../widgets/home/qr_orders_section.dart';
import '../widgets/home/ready_order_card.dart';
import '../widgets/home/support_requests_section.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late List<SupportRequest> _requests;
  late List<QrOrderRequest> _qrOrders;
  final _tableRepository = DemoTableRepository.instance;
  final _servingRepository = DemoServingRepository.instance;

  StaffRole get _role =>
      DemoSessionRepository.instance.session?.role ?? StaffRole.waiter;

  @override
  void initState() {
    super.initState();
    _requests = List.of(HomeDashboardData.supportRequests);
    _qrOrders = DemoQrOrders.build();
    _tableRepository.addListener(_refreshTables);
  }

  @override
  void dispose() {
    _tableRepository.removeListener(_refreshTables);
    super.dispose();
  }

  void _refreshTables() => setState(() {});

  int get _pendingSupportCount => _requests
      .where((request) => request.status == SupportRequestStatus.pending)
      .length;

  void _acceptRequest(int index) {
    setState(() {
      _requests[index] = _requests[index].copyWith(
        status: SupportRequestStatus.accepted,
      );
    });
    _showMessage('Đã tiếp nhận yêu cầu tại bàn ${_requests[index].tableCode}.');
  }

  void _acceptQrOrder(int index) {
    setState(() {
      _qrOrders[index] = _qrOrders[index].copyWith(
        status: QrOrderStatus.accepted,
      );
    });
    _showMessage(
      'Đã tiếp nhận ${_qrOrders[index].code} tại bàn ${_qrOrders[index].tableCode}. Đơn chưa tự chuyển trạng thái Bar.',
    );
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
          itemCount: _qrOrders.length,
          itemBuilder: (sheetContext, index) {
            final order = _qrOrders[index];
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
          itemCount: _requests.length,
          itemBuilder: (sheetContext, index) {
            final request = _requests[index];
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
    final readyTasks = _servingRepository.tasks
        .where((task) => task.item.status == OrderItemStatus.ready)
        .toList();
    if (readyTasks.isEmpty) return null;
    final task = readyTasks.first;
    final table = _tableRepository.findByCode(task.tableCode);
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
    _showUnavailable(
      ['Trang chủ', 'Bàn', 'Đơn hàng', 'Thông báo', 'Cá nhân'][index],
    );
  }

  void _handleQuickAction(String action) {
    if (action == 'Sơ đồ bàn') {
      Navigator.pushReplacementNamed(context, '/tables');
      return;
    }
    if (action == 'Món cần phục vụ') {
      Navigator.pushNamed(context, '/orders');
      return;
    }
    _showUnavailable(action);
  }

  @override
  Widget build(BuildContext context) {
    final readyOrder = _readyOrder;
    final readyTasks = _servingRepository.tasks
        .where((task) => task.item.status == OrderItemStatus.ready)
        .toList();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            HomeHeader(onUnavailable: _showUnavailable, roleLabel: _role.label),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (readyOrder != null) ...[
                      ReadyOrderCard(
                        order: readyOrder,
                        onViewDetails: () => _showReadyOrder(readyOrder),
                      ),
                      const SizedBox(height: 20),
                    ],
                    QrOrdersSection(
                      orders: _qrOrders,
                      onView: _showQrOrder,
                      onAccept: _acceptQrOrder,
                      onViewAll: _showAllQrOrders,
                    ),
                    const SizedBox(height: 20),
                    SupportRequestsSection(
                      requests: _requests,
                      onAccept: _acceptRequest,
                      onChangeTable: (_) =>
                          Navigator.pushReplacementNamed(context, '/tables'),
                      onViewAll: _showAllSupportRequests,
                    ),
                    const SizedBox(height: 20),
                    QuickActionsSection(
                      canManagePayments: _role == StaffRole.cashier,
                      onAction: _handleQuickAction,
                    ),
                    const SizedBox(height: 20),
                    BarOrdersSection(
                      orders: HomeDashboardData.barOrders,
                      onView: _showBarOrder,
                    ),
                    const SizedBox(height: 12),
                    OperationsSection(
                      pendingSupportCount: _pendingSupportCount,
                      completedItemCount: readyTasks.fold(
                        0,
                        (sum, task) => sum + task.item.quantity,
                      ),
                      completedOrderCount: readyTasks
                          .map((task) => task.orderCode)
                          .toSet()
                          .length,
                      occupiedTableCount: _tableRepository.countByStatus(
                        TableStatus.occupied,
                      ),
                      totalTableCount: _tableRepository.tables.length,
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
        notificationCount: DemoNotificationRepository.instance.unreadCount,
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
