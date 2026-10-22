import 'package:flutter/material.dart';

import '../models/serving_task.dart';
import '../models/staff_session.dart';
import '../models/table_model.dart';
import '../repositories/demo_serving_repository.dart';
import '../repositories/demo_session_repository.dart';
import '../repositories/demo_notification_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/serving/serving_status_filter.dart';
import '../widgets/serving/serving_task_card.dart';
import '../widgets/serving/serving_task_detail_sheet.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({this.initialStatus = OrderItemStatus.ready, super.key});

  final OrderItemStatus initialStatus;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _servingRepository = DemoServingRepository.instance;
  late OrderItemStatus _selectedStatus;

  StaffSession? get _session => DemoSessionRepository.instance.session;
  String get _staffName => _session?.staffName ?? 'Nhân viên demo';
  bool get _canManage => _session?.can(StaffPermission.servingManage) ?? true;

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.initialStatus;
    _servingRepository.addListener(_refresh);
  }

  @override
  void dispose() {
    _servingRepository.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  List<ServingTask> get _visibleTasks => _servingRepository.tasks
      .where((task) => task.item.status == _selectedStatus)
      .toList();

  Map<OrderItemStatus, int> get _counts => {
    for (final status in ServingStatusFilter.statuses)
      status: _servingRepository.tasks
          .where((task) => task.item.status == status)
          .length,
  };

  void _claim(ServingTask task) {
    final result = _servingRepository.claim(task, _staffName);
    _showResult(
      result,
      success: 'Đã nhận phục vụ ${task.item.name} tại bàn ${task.tableCode}.',
    );
  }

  void _release(ServingTask task) {
    final result = _servingRepository.release(task, _staffName);
    _showResult(result, success: 'Đã trả nhiệm vụ về danh sách món sẵn sàng.');
  }

  void _showTaskDetails(ServingTask task) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => ServingTaskDetailSheet(task: task),
    );
  }

  Future<void> _markServed(ServingTask task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xác nhận đã phục vụ?'),
        content: Text(
          'Xác nhận ${task.item.name} đã được phục vụ tại bàn ${task.tableCode}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Đã phục vụ'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = _servingRepository.markServed(task, _staffName);
    _showResult(
      result,
      success: 'Đã cập nhật món được phục vụ tại bàn ${task.tableCode}.',
    );
  }

  void _showResult(ServingActionResult result, {required String success}) {
    final message = switch (result) {
      ServingActionResult.success => success,
      ServingActionResult.alreadyClaimed =>
        'Nhiệm vụ đã được nhân viên khác nhận hoặc bạn không có quyền xử lý.',
      ServingActionResult.invalidState =>
        'Trạng thái món đã thay đổi. Danh sách đã được cập nhật.',
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _selectNavigation(int index) {
    if (index == 2) return;
    if (index == 0) {
      Navigator.pushReplacementNamed(context, '/home');
    } else if (index == 1) {
      Navigator.pushReplacementNamed(context, '/tables');
    } else if (index == 3) {
      Navigator.pushReplacementNamed(context, '/notifications');
    } else if (index == 4) {
      Navigator.pushReplacementNamed(context, '/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _visibleTasks;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Theo dõi & phục vụ món',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              'Trạng thái từng món theo thời gian thực',
              style: TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          ServingStatusFilter(
            selected: _selectedStatus,
            counts: _counts,
            onSelected: (status) => setState(() => _selectedStatus = status),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: tasks.isEmpty
                ? _EmptyServingState(status: _selectedStatus)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return ServingTaskCard(
                        task: task,
                        currentStaffName: _staffName,
                        canManage: _canManage,
                        onViewDetails: () => _showTaskDetails(task),
                        onClaim: () => _claim(task),
                        onRelease: () => _release(task),
                        onServed: () => _markServed(task),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 2,
        notificationCount: DemoNotificationRepository.instance.unreadCount,
        onSelected: _selectNavigation,
      ),
    );
  }
}

class _EmptyServingState extends StatelessWidget {
  const _EmptyServingState({required this.status});

  final OrderItemStatus status;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.task_alt, color: AppColors.tertiary, size: 42),
          const SizedBox(height: 10),
          Text(
            'Không có món ở trạng thái ${status.label.toLowerCase()}.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    ),
  );
}
