import 'package:flutter/material.dart';
import '../../models/authentication_models.dart';
import '../../models/main_operations.dart';
import '../../repositories/main_operations_repository.dart';
import '../../repositories/main_table_detail_repository.dart';
import '../../services/main_backend_client.dart';
import '../../repositories/main_session_bill_repository.dart';
import '../../repositories/main_split_bill_repository.dart';
import '../../screens/main_split_bill_screen.dart';
import '../../screens/main_session_discount_screen.dart';
import 'main_table_action_notice.dart';
import 'seating_link_sheet.dart';
import '../../models/seating_link.dart';
import 'table_detail_app_bar.dart';
import 'table_target_sheet.dart';
import 'table_transfer_pending_dialog.dart';
import 'table_transfer_history_sheet.dart';

/// Main mutations never fall through to Demo controllers.
class MainTableActionHandler {
  MainTableActionHandler(this.source, this.details);
  final MainOperationsRepository source;
  final MainTableDetailRepository details;
  bool _busy = false;

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String message,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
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
      ) ==
      true;

  Future<void> run(
    BuildContext context,
    TableDetailMenuAction action,
    Future<void> Function(MainDiningTable) onTransferred,
  ) async {
    if (_busy) return;
    _busy = true;
    try {
      if (source.identity.user?.canOperateCounter != true ||
          source.identity.user?.mustChangePassword != false) {
        throw const AuthenticationException(
          'Tài khoản chưa đủ quyền thao tác.',
        );
      }
      if (action == TableDetailMenuAction.operationHistory) {
        await _history(context, onTransferred);
        return;
      }
      final pending = source.tableTransfers.pendingForTable(
        details.diningTable.id,
      );
      if (pending != null && action == TableDetailMenuAction.moveTable) {
        final completed = await showDialog<bool>(
          context: context,
          builder: (_) => TableTransferPendingDialog(
            check: () => source.tableTransfers.resume(pending),
            sessionId: pending.sessionId,
            targetId: pending.target.id,
            branchId: pending.target.branchId,
            operationId: pending.operationId,
            acknowledged: pending.operationId != null,
          ),
        );
        if (!context.mounted) return;
        if (completed == true) {
          await onTransferred(pending.target);
        } else {
          await details.refresh();
        }
        return;
      }
      if (pending != null) {
        throw const AuthenticationException(
          'Xác minh chuyển bàn cũ trước khi thay đổi phiên.',
        );
      }
      if (details.sessionId == null) {
        throw const AuthenticationException(
          'Chưa có phiên đang mở hoặc chưa đủ quyền thao tác.',
        );
      }
      final session = details.sessionId!;
      if (action == TableDetailMenuAction.mergeTable) {
        await _seating(context, session);
        return;
      }
      if (action == TableDetailMenuAction.adjustBill) {
        await details.refresh();
        if (details.sessionId != session ||
            !details.sessionVerified ||
            details.loadError != null) {
          throw const AuthenticationException(
            'Phiên bàn đã thay đổi. Tải lại trước khi giảm giá.',
          );
        }
        if (!context.mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => MainSessionDiscountScreen(
              repository: source.sessionDiscount(
                session,
                details.diningTable.branchId,
              ),
            ),
          ),
        );
        await details.refresh();
        return;
      }
      if (action == TableDetailMenuAction.splitBill) {
        await details.refresh();
        if (details.sessionId != session ||
            !details.sessionVerified ||
            details.loadError != null) {
          throw const AuthenticationException(
            'Phiên bàn đã thay đổi. Tải lại trước khi xem nhóm thanh toán.',
          );
        }
        final payments = MainSessionBillRepository(
          source,
          session,
          details.diningTable.branchId,
        );
        try {
          await payments.refresh();
          final bill = payments.bill;
          if (bill == null) {
            throw AuthenticationException(
              payments.error ?? 'Chưa xác minh được hóa đơn phiên bàn.',
            );
          }
          if (!context.mounted) return;
          await Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => MainSplitBillScreen(
                repository: MainSplitBillRepository(
                  source.identity,
                  bill.id,
                  session,
                  details.diningTable.branchId,
                ),
              ),
            ),
          );
          await details.refresh();
        } finally {
          payments.dispose();
        }
        return;
      }
      if (action == TableDetailMenuAction.moveTable) {
        await details.refresh();
        if (details.sessionId != session ||
            !details.sessionVerified ||
            details.checkoutLocked ||
            details.loadError != null) {
          throw const AuthenticationException(
            'Phiên đã thay đổi hoặc Bill đang khóa/thanh toán. Không thể chuyển bàn.',
          );
        }
        final areas = await source.floorPlan(details.diningTable.branchId);
        final sessions = await source.sessions(details.diningTable.branchId);
        final occupied = sessions.map((s) => s.tableId).toSet();
        final targets = areas
            .expand((a) => a.tables)
            .where(
              (t) =>
                  t.id != details.diningTable.id &&
                  t.status == 'Available' &&
                  !occupied.contains(t.id),
            )
            .toList();
        if (!context.mounted) return;
        final code = await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          builder: (_) => TableTargetSheet(
            source: details.table,
            targets: targets.map((t) => t.presentation()).toList(),
            mode: TableTargetMode.move,
            description:
                'Bàn trống cùng chi nhánh. Chuyển nguyên phiên, không đổi món hoặc giá tiền.',
          ),
        );
        if (code == null || !context.mounted) return;
        final target = targets.firstWhere((t) => t.code == code);
        if (!await _confirm(
              context,
              'Chuyển sang bàn ${target.code}?',
              'Các lượt chưa thanh toán sẽ đi cùng phiên bàn. Không tạo lại đơn hoặc phiếu pha chế.',
            ) ||
            !context.mounted) {
          return;
        }
        final result = await source.transferTableSession(
          session,
          details.diningTable,
          target,
        );
        if (!context.mounted) return;
        if (result['syncStatus'] != 'COMPLETED') {
          final completed = await showDialog<bool>(
            context: context,
            builder: (_) => TableTransferPendingDialog(
              check: () =>
                  source.tableTransfers.status(result['operationId'] as String),
              sessionId: session,
              targetId: target.id,
              branchId: target.branchId,
              operationId: result['operationId'] as String,
            ),
          );
          if (!context.mounted) return;
          if (completed != true) {
            await details.refresh();
            return;
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã chuyển sang bàn ${target.code} và xác minh đồng bộ.',
            ),
          ),
        );
        await onTransferred(target);
      } else if (action == TableDetailMenuAction.endSession) {
        if (!await _confirm(
              context,
              'Kết thúc phiên phục vụ?',
              'Chỉ kết thúc khi không còn nợ. Không xác nhận thu tiền hoặc đã dọn bàn.',
            ) ||
            !context.mounted) {
          return;
        }
        await source.closeTableSession(session, details.diningTable.branchId);
        await details.refresh();
      } else {
        throw const AuthenticationException(
          'Thao tác này chưa có luồng dữ liệu thật tương ứng.',
        );
      }
    } on SessionExpiredException {
      if (context.mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is MainBackendException
                  ? switch (error.statusCode) {
                      403 => 'Tài khoản không đủ quyền thao tác với phiên này.',
                      409 =>
                        'Phiên hoặc bàn đích đã thay đổi. Tải lại trước khi thử tiếp.',
                      503 => 'Hệ thống chưa bật chức năng này.',
                      _ =>
                        'Chưa xác minh được kết quả. Vui lòng tải lại trước khi thao tác tiếp.',
                    }
                  : error is AuthenticationException
                  ? error.message
                  : 'Chưa xác minh được kết quả. Vui lòng tải lại trước khi thao tác tiếp.',
            ),
          ),
        );
      }
    } finally {
      _busy = false;
    }
  }

  /// "Ghép bàn" means seating together with separate bills. Nothing moves between sessions.
  /// Backend answers null while the feature is off: the cashier then sees why nothing happened.
  Future<void> _seating(BuildContext context, String session) async {
    final link = await source.seatingLink(session);
    if (!context.mounted) return;
    if (link == null) {
      await showDialog<void>(
        context: context,
        builder: (_) => const MainTableActionNotice(),
      );
      return;
    }
    final open = await source.sessions(details.diningTable.branchId);
    if (!context.mounted) return;
    if (!open.any((s) => s.id == session)) {
      throw const AuthenticationException(
        'Phiên bàn đã thay đổi. Tải lại trước khi liên kết bàn.',
      );
    }
    final inGroup = {for (final m in link.members) m.sessionId};
    final choice = await showModalBottomSheet<SeatingLinkChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SeatingLinkSheet(
        tableCode: details.diningTable.code,
        current: link,
        candidates: [
          for (final s in open)
            if (s.id != session && !inGroup.contains(s.id)) s,
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice.unlink) {
      if (!await _confirm(
            context,
            'Gỡ liên kết bàn ${details.diningTable.code}?',
            'Chỉ bỏ nhãn ngồi cùng nhau. Món, hóa đơn và tiền không thay đổi.',
          ) ||
          !context.mounted) {
        return;
      }
      await source.unlinkSeating(session);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã gỡ liên kết bàn ${details.diningTable.code}.'),
        ),
      );
      return;
    }
    final target = open.firstWhere((s) => s.id == choice.targetSessionId);
    if (!await _confirm(
          context,
          'Liên kết ${details.diningTable.code} với ${target.tableCode}?',
          'Hai bàn ngồi cùng nhau nhưng vẫn thanh toán riêng. Không gộp món hoặc hóa đơn.',
        ) ||
        !context.mounted) {
      return;
    }
    final result = await source.linkSeating(session, target.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã liên kết: ${result.members.map((m) => m.tableCode).join(' + ')}. Mỗi bàn vẫn thanh toán riêng.',
        ),
      ),
    );
  }

  Future<void> _history(
    BuildContext context,
    Future<void> Function(MainDiningTable) onTransferred,
  ) async {
    final rows = await source.tableTransfers.historyForTable(
      details.diningTable,
    );
    final names = await source.actors.names(
      rows.map((r) => r['actorId']).whereType<String>(),
    );
    if (!context.mounted) return;
    final selected = await showModalBottomSheet<JsonObject>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TableTransferHistorySheet(rows: rows, names: names),
    );
    if (selected == null || !context.mounted) return;
    final completed = await showDialog<bool>(
      context: context,
      builder: (_) => TableTransferPendingDialog(
        check: () => source.tableTransfers.status(selected['id'] as String),
        sessionId: selected['sessionId'] as String,
        targetId: selected['tableId'] as String,
        branchId: details.diningTable.branchId,
        operationId: selected['id'] as String,
      ),
    );
    if (completed != true || !context.mounted) return;
    final sessions = await source.sessions(details.diningTable.branchId);
    if (!sessions.any(
      (s) => s.id == selected['sessionId'] && s.tableId == selected['tableId'],
    )) {
      throw const AuthenticationException(
        'Phiên đã đóng hoặc đã chuyển tiếp sang bàn khác. Tải lại lịch sử để đối chiếu.',
      );
    }
    final target = await source.table(
      selected['tableId'] as String,
      details.diningTable.branchId,
    );
    if (context.mounted) await onTransferred(target);
  }
}
