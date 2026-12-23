import 'package:flutter/material.dart';

import '../../desktop/desktop_auth.dart';
import '../../desktop/desktop_settings_info.dart';
import '../../desktop/desktop_workbench.dart';
import '../../theme/app_theme.dart';
import 'barista_devices_card.dart';
import 'kds_board.dart';
import 'kds_history_view.dart';
import 'notifications_view.dart';
import 'page_header.dart';
import 'payslips_view.dart';
import 'schedule_view.dart';
import 'settings_view.dart';

/// The Barista workspace: the tickets to make and, beside them, the finished tickets, the notifications and the employee's own schedule and
/// shift sign-ups. Without those pages (Demo has no workforce or history) it is just the tickets.
class BaristaBoard extends StatelessWidget {
  const BaristaBoard({
    required this.workbench,
    required this.info,
    this.user,
    this.onSignOut,
    this.sectionsInSidebar = false,
    super.key,
  });
  final DesktopWorkbench workbench;

  /// Facts for the Cài đặt page (the app passes the build's own), who is signed in, and the sign-out the shell already confirms and performs.
  final DesktopSettingsInfo info;
  final DesktopUser? user;
  final VoidCallback? onSignOut;

  /// Wide and medium windows list the parts in the sidebar; a narrow one keeps them as chips above the content.
  final bool sectionsInSidebar;

  @override
  Widget build(BuildContext context) {
    final kds = workbench.kds!;
    final tickets = KdsBoard(controller: kds, realtime: workbench.kdsRealtime);
    if (!workbench.hasBaristaPages) return tickets;
    return ListenableBuilder(
      listenable: workbench.baristaChanges,
      builder: (context, _) {
        final current = workbench.baristaSection.value;
        // A page with no header of its own gets one in the window that has the sidebar, as the Cashier's pages do.
        Widget titled(String title, String subtitle, Widget page) =>
            sectionsInSidebar
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DesktopPageHeader(title: title, subtitle: subtitle),
                  Expanded(child: page),
                ],
              )
            : page;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!sectionsInSidebar) _SectionBar(workbench: workbench),
            Expanded(
              child: switch (current) {
                BaristaSection.tickets => tickets,
                BaristaSection.history => titled(
                  'Lịch sử phiếu',
                  'Các phiếu quầy đã làm xong hoặc đã hủy',
                  ListenableBuilder(
                    listenable: workbench.baristaHistory!,
                    builder: (context, _) =>
                        KdsHistoryView(controller: workbench.baristaHistory!),
                  ),
                ),
                BaristaSection.notifications => titled(
                  'Thông báo',
                  'Đơn mới cần pha và đơn cần làm lại',
                  ListenableBuilder(
                    listenable: workbench.baristaNotifications!,
                    builder: (context, _) => NotificationsView(
                      notifications: workbench.baristaNotifications!,
                      actionFor: (item) => switch (item['kind']) {
                        'NewOrder' || 'Remake' => (
                          label: 'Mở ${BaristaSection.tickets.label}',
                          open: () => workbench.showBaristaSection(
                            BaristaSection.tickets,
                          ),
                        ),
                        _ => null,
                      },
                    ),
                  ),
                ),
                BaristaSection.schedule => titled(
                  'Lịch làm & Đăng ký ca',
                  'Lịch Quản lý xếp cho bạn, xác nhận ca và nhận ca đang cần người',
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      sectionsInSidebar ? 16 : 12,
                      sectionsInSidebar ? 0 : 12,
                      sectionsInSidebar ? 16 : 12,
                      0,
                    ),
                    child: ListenableBuilder(
                      listenable: workbench.baristaSchedule!,
                      builder: (context, _) =>
                          ScheduleView(controller: workbench.baristaSchedule!),
                    ),
                  ),
                ),
                BaristaSection.payslips => titled(
                  'Bảng lương',
                  'Phiếu lương các kỳ Quản lý đã chốt, xác nhận đã nhận tiền và tài khoản nhận lương',
                  PayslipsView(controller: workbench.baristaPayslips!),
                ),
                BaristaSection.settings => titled(
                  'Cài đặt',
                  'Tài khoản, kết nối và máy in của máy này',
                  SettingsView(
                    listenable: workbench.baristaSection,
                    devices: BaristaDevicesCard.new,
                    appName: 'AICOS Quầy pha chế (Windows)',
                    info: info,
                    realtime: workbench.kdsRealtime,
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
}

/// The parts as chips above the content, for a window too narrow for the sidebar.
class _SectionBar extends StatelessWidget {
  const _SectionBar({required this.workbench});
  final DesktopWorkbench workbench;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in BaristaSection.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('barista-section-${item.name}'),
                selected: workbench.baristaSection.value == item,
                onSelected: (_) => workbench.showBaristaSection(item),
                label: Text(
                  workbench.baristaBadge(item) > 0
                      ? '${item.label} (${workbench.baristaBadge(item)})'
                      : item.label,
                ),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: workbench.baristaSection.value == item
                      ? Colors.white
                      : AppColors.onSurface,
                ),
                selectedColor: AppColors.primaryContainer,
                checkmarkColor: Colors.white,
              ),
            ),
        ],
      ),
    ),
  );
}
