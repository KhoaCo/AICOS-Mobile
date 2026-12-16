import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/demo_table_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/main_workforce_repository.dart';
import 'demo/demo_kitchen.dart';
import 'desktop_auth.dart';
import 'desktop_cashier_controller.dart';
import 'desktop_kds_controller.dart';
import 'desktop_pos_controller.dart';
import 'desktop_schedule_controller.dart';
import 'main_kds_source.dart';
import 'realtime/realtime_coordinator.dart';
import 'realtime/realtime_link.dart';
import 'receipts/desktop_receipt_printer.dart';
import 'receipts/receipt_files.dart';
import 'recovery_journal.dart';

/// What the Barista workspace shows: the tickets to make, or the employee's own schedule.
enum BaristaSection {
  tickets('Phiếu pha chế'),
  schedule('Lịch làm & Đăng ký ca');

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

  /// Which part of the Barista workspace is on screen. Kept here so a resize or a maximise does not send the employee back to the tickets.
  final ValueNotifier<BaristaSection> baristaSection = ValueNotifier(
    BaristaSection.tickets,
  );

  /// Keep the Barista / Cashier workspace fresh (null in Demo and when the app runs without realtime).
  final RealtimeCoordinator? kdsRealtime;
  final RealtimeCoordinator? cashierRealtime;

  bool get isDemo => kitchen != null;

  /// Shows a part of the Barista workspace. The schedule is read again whenever it is opened; what is already on screen stays while the
  /// quiet read runs.
  void showBaristaSection(BaristaSection next) {
    baristaSection.value = next;
    final schedule = baristaSchedule;
    if (next == BaristaSection.schedule && schedule != null) {
      unawaited(schedule.load(quiet: schedule.loaded));
    }
  }

  void dispose() {
    kdsRealtime?.dispose();
    cashierRealtime?.dispose();
    kds?.dispose();
    pos?.dispose();
    cashier?.dispose();
    baristaSchedule?.dispose();
    baristaSection.dispose();
  }
}
