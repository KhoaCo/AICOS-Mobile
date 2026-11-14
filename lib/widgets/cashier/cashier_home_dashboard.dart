import 'package:flutter/material.dart';
import '../../controllers/cashier_dashboard_controller.dart';
import '../../models/main_identity.dart';
import '../../models/cashier_dashboard_data.dart';
import 'cashier_dashboard_header.dart';
import 'cashier_shift_card.dart';
import 'cashier_payment_summary.dart';
import 'cashier_quick_actions.dart';
import 'cashier_pending_bills.dart';
import 'cashier_recent_activity.dart';

class CashierHomeDashboard extends StatelessWidget {
  const CashierHomeDashboard({
    required this.controller,
    required this.user,
    required this.branch,
    required this.onShift,
    required this.onTables,
    required this.onTakeaway,
    required this.onOverview,
    required this.onBills,
    required this.onBill,
    required this.onNotifications,
    required this.onProfile,
    super.key,
  });
  final CashierDashboardController controller;
  final MainIdentity user;
  final String branch;
  final VoidCallback onShift,
      onTables,
      onTakeaway,
      onOverview,
      onBills,
      onNotifications,
      onProfile;
  final ValueChanged<CashierPendingBill> onBill;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) => RefreshIndicator(
      onRefresh: controller.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          CashierDashboardHeader(
            user: user,
            branch: branch,
            onNotifications: onNotifications,
            onProfile: onProfile,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (controller.busy) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                  const SizedBox(
                    height: 80,
                    child: Card(
                      child: Center(child: Text('Đang tải dữ liệu thu ngân…')),
                    ),
                  ),
                ],
                if (!controller.busy)
                  CashierShiftCard(
                    shift: controller.currentShift,
                    lastClosed: controller.lastClosed,
                    error: controller.shiftError,
                    onManage: onShift,
                  ),
                const SizedBox(height: 16),
                CashierPaymentSummary(
                  data: controller.collections,
                  period: controller.period,
                  error: controller.collectionsError,
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onOverview,
                    icon: const Icon(Icons.bar_chart),
                    label: const Text('Xem tổng quan thu ngân'),
                  ),
                ),
                CashierQuickActions(
                  onTables: onTables,
                  onTakeaway: onTakeaway,
                  onShift: onShift,
                  onHistory: onOverview,
                  transferEnabled: controller.transferEnabled,
                ),
                const SizedBox(height: 16),
                CashierPendingBills(
                  bills: controller.bills.take(5).toList(),
                  checkedSessions: controller.checkedSessions,
                  error: controller.billsError,
                  loading: controller.busy,
                  onBill: onBill,
                  onAll: onBills,
                  onMore: null,
                ),
                const SizedBox(height: 16),
                CashierRecentActivity(
                  activities: controller.activities.take(5).toList(),
                  onAll: onOverview,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: controller.busy ? null : controller.load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tải lại dữ liệu'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
