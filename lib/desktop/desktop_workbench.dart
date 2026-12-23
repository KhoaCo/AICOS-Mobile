import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/demo_table_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/main_workforce_repository.dart';
import 'demo/demo_kitchen.dart';
import 'desktop_auth.dart';
import 'desktop_cashier_controller.dart';
import 'desktop_kds_controller.dart';
import 'desktop_kds_history_controller.dart';
import 'desktop_pos_controller.dart';
import 'desktop_payslips_controller.dart';
import 'desktop_schedule_controller.dart';
import 'desktop_shifts_controller.dart';
import 'main_kds_history_source.dart';
import 'main_kds_source.dart';
import 'realtime/realtime_coordinator.dart';
import 'realtime/realtime_link.dart';
import 'receipts/desktop_receipt_printer.dart';
import 'receipts/receipt_files.dart';
import 'recovery_journal.dart';

/// What the Barista workspace shows: the tickets to make, the ones already made, the notifications, or the employee's own schedule.
enum BaristaSection {
  tickets('Phiếu pha chế'),
  history('Lịch sử phiếu'),
  notifications('Thông báo'),
  schedule('Lịch làm & Đăng ký ca'),
  payslips('Bảng lương'),
  settings('Cài đặt');

  const BaristaSection(this.label);
  final String label;
}

/// The workspace state of one signed-in user. It is created at sign-in and disposed at sign-out; the shell and the layout widgets only
/// read it, so a resize, maximise or restore rebuilds widgets but never the cart, the selected ticket or a command in flight.
///
/// Demo has working controllers for both workspaces. A Main session has the Barista controller on the real Backend (D3) and a read-only
/// Cashier controller (D4a: dashboard and tables); ordering and payment arrive with the next D4 slices. Main never borrows Demo data.
class DesktopWorkbench {
  DesktopWorkbench._({
    this.kitchen,
    this.kds,
    this.pos,
    this.cashier,
    this.baristaSchedule,
    this.baristaPayslips,
    this.baristaHistory,
    this.baristaNotifications,
    this.kdsRealtime,
    this.cashierRealtime,
  });

  factory DesktopWorkbench.demo(DesktopUser user, {DemoKitchen? kitchen}) {
    final shared = kitchen ?? DemoKitchen();
    DemoTableRepository.instance.resetDemoData();
    final kds = user.can(DesktopWorkspace.barista)
        ? (DesktopKdsController(
            source: DemoKdsSource(shared),
            actorName: user.name,
          )..load())
        : null;
    final pos = user.can(DesktopWorkspace.cashier)
        ? DesktopPosController(
            tables: DemoTableRepository.instance,
            kitchen: shared,
            staffName: user.name,
          )
        : null;
    return DesktopWorkbench._(kitchen: shared, kds: kds, pos: pos);
  }

  /// A session whose workspaces are not connected to anything yet: every workspace shows its "not connected" state.
  factory DesktopWorkbench.unconnected() => DesktopWorkbench._();

  /// A server session. The Barista workspace reads and commands through the real Backend; the Cashier workspace only reads (dashboard,
  /// tables, bills). [onExpired] is called when the Backend ends the sign-in.
  factory DesktopWorkbench.main(
    DesktopUser user,
    MainOperationsRepository operations, {
    required RecoveryJournal journal,
    VoidCallback? onExpired,
    bool? paymentsEnabled,
    RealtimeSetup? realtime,
    DesktopReceiptPrinter receiptPrinter = const UnavailableReceiptPrinter(),
    ReceiptFileSaver receiptFiles = const DocumentsReceiptSaver(),
  }) {
    final branch = user.branchId;
    final kds = user.can(DesktopWorkspace.barista) && branch != null
        ? (DesktopKdsController(
            source: MainKdsSource(operations, branch),
            actorName: user.name,
            actorId: user.id,
            onExpired: onExpired,
          )..load())
        : null;
    final cashier = user.can(DesktopWorkspace.cashier) && branch != null
        ? (DesktopCashierController(
            operations: operations,
            branchId: branch,
            journal: journal,
            onExpired: onExpired,
            paymentsEnabled: paymentsEnabled,
            receiptPrinter: receiptPrinter,
            receiptFiles: receiptFiles,
          )..load())
        : null;
    // The Barista employee's own schedule and shift sign-ups (the same pages the Cashier has).
    final baristaSchedule = user.can(DesktopWorkspace.barista) && branch != null
        ? DesktopScheduleController(
            repository: MainWorkforceRepository(operations.identity, branch),
            onExpired: onExpired,
          )
        : null;
    // The Barista employee's payslips and salary account (the same page the Cashier has).
    final baristaPayslips = user.can(DesktopWorkspace.barista) && branch != null
        ? DesktopPayslipsController(
            repository: MainWorkforceRepository(operations.identity, branch),
            onExpired: onExpired,
          )
        : null;
    // The finished tickets and the staff notifications of the Barista: the same Backend reads the phone app has.
    final baristaHistory = user.can(DesktopWorkspace.barista) && branch != null
        ? DesktopKdsHistoryController(
            source: MainKdsHistorySource(operations, branch),
            actorName: user.name,
            actorId: user.id,
            onExpired: onExpired,
          )
        : null;
    final baristaNotifications =
        user.can(DesktopWorkspace.barista) && branch != null
        ? DesktopNotificationsController(
            read: () => operations.notifications(pageSize: 100),
            markRead: operations.markNotificationRead,
            markAllRead: operations.markAllNotificationsRead,
            filters: NoticeFilter.barista,
            onExpired: onExpired,
          )
        : null;
    // Live updates and the safety poll: hints become quiet reads. Each channel is the one the role may join (bar or cashier screens).
    RealtimeCoordinator? coordinator(
      RealtimeChannel channel,
      Future<void> Function(Set<String>) refresh,
    ) => realtime == null
        ? null
        : (RealtimeCoordinator(
            refresh: refresh,
            now: realtime.now,
            linkFactory: realtime.link?.call(channel, branch!),
          )..start());
    return DesktopWorkbench._(
      kds: kds,
      cashier: cashier,
      baristaSchedule: baristaSchedule,
      baristaPayslips: baristaPayslips,
      baristaHistory: baristaHistory,
      baristaNotifications: baristaNotifications,
      kdsRealtime: kds == null
          ? null
          : coordinator(RealtimeChannel.kitchen, kds.refreshLive),
      cashierRealtime: cashier == null
          ? null
          : coordinator(RealtimeChannel.pos, cashier.refreshLive),
    );
  }

  final DemoKitchen? kitchen;
  final DesktopKdsController? kds;
  final DesktopPosController? pos;

  /// The Cashier workspace on the real Backend (read-only for now); null in Demo, where [pos] is used.
  final DesktopCashierController? cashier;

  /// The Barista employee's schedule on the real Backend; null in Demo (there is no workforce there).
  final DesktopScheduleController? baristaSchedule;

  /// The Barista employee's payslips on the real Backend; null in Demo.
  final DesktopPayslipsController? baristaPayslips;

  /// The tickets the bar has finished, and the staff notifications; both null in Demo.
  final DesktopKdsHistoryController? baristaHistory;
  final DesktopNotificationsController? baristaNotifications;

  /// Which part of the Barista workspace is on screen. Kept here so a resize or a maximise does not send the employee back to the tickets.
  final ValueNotifier<BaristaSection> baristaSection = ValueNotifier(
    BaristaSection.tickets,
  );

  /// Keep the Barista / Cashier workspace fresh (null in Demo and when the app runs without realtime).
  final RealtimeCoordinator? kdsRealtime;
  final RealtimeCoordinator? cashierRealtime;

  bool get isDemo => kitchen != null;

  /// The Barista pages beside the tickets (finished tickets, notifications, schedule) exist on the real Backend only.
  bool get hasBaristaPages => baristaSchedule != null;

  /// Changes to what the Barista sidebar and chips show: the chosen part, and the numbers on the schedule and the notifications.
  Listenable get baristaChanges => Listenable.merge([
    baristaSection,
    ?baristaSchedule,
    ?baristaPayslips,
    ?baristaNotifications,
  ]);

  /// The number shown on a Barista part: the shifts waiting for the employee's confirmation, or the notifications not read yet.
  int baristaBadge(BaristaSection section) => switch (section) {
    BaristaSection.schedule => baristaSchedule?.toConfirm.length ?? 0,
    BaristaSection.payslips => baristaPayslips?.toConfirm ?? 0,
    BaristaSection.notifications =>
      baristaNotifications?.items.where((n) => n['isRead'] != true).length ?? 0,
    _ => 0,
  };

  /// Shows a part of the Barista workspace. A page is read again whenever it is opened; what is already on screen stays while the
  /// quiet read runs.
  void showBaristaSection(BaristaSection next) {
    baristaSection.value = next;
    switch (next) {
      case BaristaSection.tickets:
        break;
      case BaristaSection.history:
        final history = baristaHistory;
        if (history != null) unawaited(history.load(quiet: history.loaded));
      case BaristaSection.notifications:
        final notifications = baristaNotifications;
        if (notifications != null) {
          unawaited(notifications.load(quiet: notifications.items.isNotEmpty));
        }
      case BaristaSection.settings:
        break;
      case BaristaSection.schedule:
        final schedule = baristaSchedule;
        if (schedule != null) unawaited(schedule.load(quiet: schedule.loaded));
      case BaristaSection.payslips:
        final payslips = baristaPayslips;
        if (payslips != null) unawaited(payslips.load(quiet: payslips.loaded));
    }
  }

  void dispose() {
    kdsRealtime?.dispose();
    cashierRealtime?.dispose();
    kds?.dispose();
    pos?.dispose();
    cashier?.dispose();
    baristaSchedule?.dispose();
    baristaPayslips?.dispose();
    baristaHistory?.dispose();
    baristaNotifications?.dispose();
    baristaSection.dispose();
  }
}
