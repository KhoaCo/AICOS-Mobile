import 'package:flutter/material.dart';

import '../../desktop/desktop_auth.dart';
import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_settings_info.dart';
import '../../desktop/realtime/realtime_coordinator.dart';
import '../../theme/app_theme.dart';
import 'cashier_home_view.dart';
import 'notifications_view.dart';
import 'cashier_order_view.dart';
import 'cashier_orders_view.dart';
import 'cashier_reports_view.dart';
import 'payslips_view.dart';
import 'schedule_view.dart';
import 'cashier_devices_card.dart';
import 'settings_view.dart';
import 'cashier_transactions_view.dart';
import 'cashier_shifts_view.dart';
import 'cashier_work_orders_view.dart';
import 'cashier_tables_view.dart';
import 'desktop_state_views.dart';
import 'page_header.dart';
import 'realtime_chip.dart';
import 'recovery_banner.dart';

/// The Cashier workspace on the real Backend: a header (greeting, shift state, live connection, refresh, notification bell), the recovery
/// banner and the selected section. With room, the sections are items of the sidebar; in a narrow window they are chips above the content.
class CashierMainBoard extends StatelessWidget {
  const CashierMainBoard({
    required this.controller,
    required this.info,
    this.realtime,
    this.user,
    this.sectionsInSidebar = false,
    this.onSignOut,
    super.key,
  });
  final DesktopCashierController controller;
  final RealtimeCoordinator? realtime;

  /// Who is signed in, for the greeting.
  final DesktopUser? user;
  final bool sectionsInSidebar;

  /// Facts for the Settings section (the app passes the build's own), and the sign-out the shell already confirms and performs.
  final DesktopSettingsInfo info;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final c = controller;
      final loading =
          c.dashboard.busy ||
          c.tablesLoading ||
          (c.section == CashierSection.takeaway && c.board.source.loading) ||
          (c.section == CashierSection.orders && c.history.loading) ||
          (c.section == CashierSection.shifts && c.shifts.loading) ||
          (c.section == CashierSection.schedule && c.schedule.loading) ||
          (c.section == CashierSection.payslips && c.payslips.loading) ||
          (c.section == CashierSection.notifications &&
              c.notifications.loading);
      final shift = c.dashboard.currentShift;
      final controls = <Widget>[
        if (!c.dashboard.busy)
          DesktopChip(
            shift == null ? 'Chưa mở ca' : 'Đang mở ca',
            color: shift == null
                ? AppColors.secondaryContainer
                : AppColors.tertiaryFixed,
            onColor: shift == null
                ? AppColors.onSecondaryContainer
                : AppColors.tertiary,
          ),
        RealtimeChip(coordinator: realtime),
        IconButton.outlined(
          key: const Key('cashier-refresh'),
          tooltip: 'Tải lại dữ liệu',
          onPressed: loading ? null : c.load,
          icon: loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh),
        ),
        IconButton.outlined(
          key: const Key('cashier-bell'),
          tooltip: 'Thông báo',
          onPressed: () => c.showSection(CashierSection.notifications),
          icon: Badge(
            isLabelVisible: c.unreadNotifications > 0,
            label: Text('${c.unreadNotifications}'),
            child: const Icon(Icons.notifications_none),
          ),
        ),
      ];
      // Sơ đồ bàn has its own page header (title, figures and these controls), so the greeting line gives way to it.
      final ownHeader =
          sectionsInSidebar &&
          (c.section == CashierSection.tables ||
              c.section == CashierSection.order ||
              c.section == CashierSection.takeaway ||
              c.section == CashierSection.orders ||
              c.section == CashierSection.reports ||
              c.section == CashierSection.shifts ||
              c.section == CashierSection.schedule ||
              c.section == CashierSection.payslips ||
              c.section == CashierSection.transactions ||
              c.section == CashierSection.notifications ||
              c.section == CashierSection.settings);
      // A page with no header of its own gets the same one: its title, a line about it, and these controls.
      Widget titled(String title, String subtitle, Widget page) => ownHeader
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DesktopPageHeader(
                  title: title,
                  subtitle: subtitle,
                  trailing: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: controls,
                  ),
                ),
                Expanded(child: page),
              ],
            )
          : page;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ownHeader)
            const SizedBox.shrink()
          else if (sectionsInSidebar)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user == null
                              ? 'Thu ngân'
                              : 'Xin chào, ${user!.name}!',
                          key: const Key('cashier-greeting'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          [
                            user?.roleLabel ?? 'Thu ngân',
                            if (shift != null) 'Ca ${shift['code'] ?? ''}',
                            c.section.label,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: controls,
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final section in CashierSection.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                key: Key('cashier-tab-${section.name}'),
                                selected: c.section == section,
                                onSelected: (_) => c.showSection(section),
                                label: Text(
                                  section == CashierSection.order &&
                                          c.order.menu.cart.isNotEmpty
                                      ? '${section.label} (${c.order.menu.totalQuantity})'
                                      : section.label,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final w in controls) ...[w, const SizedBox(width: 8)],
                ],
              ),
            ),
          RecoveryBanner(controller: c),
          Expanded(
            child: switch (c.section) {
              CashierSection.home => CashierHomeView(controller: c),
              CashierSection.tables => CashierTablesView(
                controller: c,
                branchName: user?.branchName,
                trailing: ownHeader
                    ? Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: controls,
                      )
                    : null,
              ),
              CashierSection.takeaway => CashierWorkOrdersView(
                controller: c,
                trailing: ownHeader
                    ? Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: controls,
                      )
                    : null,
              ),
              CashierSection.orders => CashierOrdersView(
                controller: c,
                trailing: ownHeader
                    ? Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: controls,
                      )
                    : null,
              ),
              CashierSection.shifts => titled(
                'Ca thu ngân',
                'Các ca làm việc của chi nhánh và tiền mặt đã thu trong từng ca',
                CashierShiftsView(controller: c),
              ),
              CashierSection.schedule => titled(
                'Lịch làm & Đăng ký ca',
                'Lịch Quản lý xếp cho bạn, xác nhận ca và nhận ca đang cần người',
                ScheduleView(controller: c.schedule),
              ),
              CashierSection.payslips => titled(
                'Bảng lương',
                'Phiếu lương các kỳ Quản lý đã chốt, xác nhận đã nhận tiền và tài khoản nhận lương',
                PayslipsView(controller: c.payslips),
              ),
              CashierSection.reports => CashierReportsView(
                controller: c,
                trailing: ownHeader
                    ? Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: controls,
                      )
                    : null,
              ),
              CashierSection.transactions => titled(
                'Lịch sử giao dịch',
                'Các khoản thu đã xác nhận, tìm theo mã tham chiếu hoặc số tiền',
                CashierTransactionsView(controller: c),
              ),
              CashierSection.notifications => titled(
                'Thông báo',
                'Món sẵn sàng, bàn xin tính tiền và yêu cầu dịch vụ',
                NotificationsView(
                  notifications: c.notifications,
                  actionFor: (item) {
                    final target = switch (item['kind']) {
                      'OrderReady' => CashierSection.takeaway,
                      'TableBillRequested' => CashierSection.tables,
                      _ => null,
                    };
                    return target == null
                        ? null
                        : (
                            label: 'Mở ${target.label}',
                            open: () => c.showSection(target),
                          );
                  },
                ),
              ),
              CashierSection.order => CashierOrderView(
                controller: c,
                trailing: ownHeader
                    ? Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: controls,
                      )
                    : null,
              ),
              CashierSection.settings => titled(
                'Cài đặt',
                'Tài khoản, kết nối và máy in của máy này',
                SettingsView(
                  listenable: c,
                  devices: () => CashierDevicesCard(controller: c),
                  appName: 'AICOS Quầy thu ngân (Windows)',
                  info: info,
                  realtime: realtime,
                  user: user,
                  onSignOut: onSignOut,
                ),
              ),
            },
          ),
        ],
      );
    },
  );
}
