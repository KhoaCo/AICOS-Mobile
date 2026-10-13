import 'package:flutter/material.dart';

import '../models/demo_table_repository.dart';
import '../models/home_dashboard_data.dart';
import '../models/table_model.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/home/bar_orders_section.dart';
import '../widgets/home/home_header.dart';
import '../widgets/home/operations_section.dart';
import '../widgets/home/order_detail_sheet.dart';
import '../widgets/home/quick_actions_section.dart';
import '../widgets/home/ready_order_card.dart';
import '../widgets/home/support_requests_section.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late List<SupportRequest> _requests;
  final _tableRepository = DemoTableRepository.instance;

  @override
  void initState() {
    super.initState();
    _requests = List.of(HomeDashboardData.supportRequests);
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

  void _showReadyOrder() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) =>
          const ReadyOrderDetailSheet(order: HomeDashboardData.readyOrder),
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
    _showUnavailable(
      ['Trang chủ', 'Bàn', 'Đơn hàng', 'Thông báo', 'Cá nhân'][index],
    );
  }

  void _handleQuickAction(String action) {
    if (action == 'Sơ đồ bàn') {
      Navigator.pushReplacementNamed(context, '/tables');
      return;
    }
    _showUnavailable(action);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            HomeHeader(onUnavailable: _showUnavailable),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ReadyOrderCard(
                      order: HomeDashboardData.readyOrder,
                      onViewDetails: _showReadyOrder,
                    ),
                    const SizedBox(height: 20),
                    SupportRequestsSection(
                      requests: _requests,
                      onAccept: _acceptRequest,
                      onChangeTable: (_) =>
                          Navigator.pushReplacementNamed(context, '/tables'),
                    ),
                    const SizedBox(height: 20),
                    QuickActionsSection(onAction: _handleQuickAction),
                    const SizedBox(height: 20),
                    BarOrdersSection(
                      orders: HomeDashboardData.barOrders,
                      onView: _showBarOrder,
                    ),
                    const SizedBox(height: 12),
                    OperationsSection(
                      pendingSupportCount: _pendingSupportCount,
                      occupiedTableCount: _tableRepository.countByStatus(
                        TableStatus.occupied,
                      ),
                      totalTableCount: _tableRepository.tables.length,
                    ),
                    const SizedBox(height: 20),
                    const _ShiftNote(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 0,
        onSelected: _selectNavigation,
      ),
    );
  }
}

class _ShiftNote extends StatelessWidget {
  const _ShiftNote();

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
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.secondaryFixed,
            child: Icon(
              Icons.tips_and_updates_outlined,
              color: AppColors.secondary,
              size: 20,
            ),
          ),
          SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LƯU Ý RUNNER CA CHIỀU',
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Khu vực Ban công (Lầu 1) chuẩn bị đón đoàn khách 8 người. Hãy kiểm tra sẵn sàng nước & thực đơn giấy.',
                  style: TextStyle(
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
