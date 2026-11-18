import 'package:flutter/material.dart';
import '../../models/authentication_models.dart';
import '../../models/main_operations.dart';
import '../../repositories/main_operations_repository.dart';
import '../../repositories/main_table_detail_repository.dart';
import '../../services/main_backend_client.dart';
import '../../repositories/main_session_bill_repository.dart';
import '../../repositories/main_split_bill_repository.dart';
import '../../repositories/main_session_discount_repository.dart';
import '../../screens/main_split_bill_screen.dart';
import '../../screens/main_session_discount_screen.dart';
import 'main_table_action_notice.dart';
import 'table_detail_app_bar.dart';
import 'table_target_sheet.dart';
import 'table_transfer_pending_dialog.dart';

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
          details.sessionId == null) {
        throw const AuthenticationException(
          'Chưa có phiên đang mở hoặc chưa đủ quyền thao tác.',
        );
      }
      final session = details.sessionId!;
      if (action == TableDetailMenuAction.mergeTable) {
        if (!context.mounted) return;
        await showDialog<void>(
          context: context,
          builder: (_) => const MainTableActionNotice(),
        );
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
              repository: MainSessionDiscountRepository(
                source,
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
      if (action == TableDetailMenuAction.operationHistory) {
        final rows = await source.tableTransfers.history(session);
        final names = await source.actors.names(
          rows.map((r) => r['actorId']).whereType<String>(),
        );
        if (!context.mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => FractionallySizedBox(
            heightFactor: .75,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Lịch sử chuyển bàn',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final row in rows)
                    ListTile(
                      title: Text('${row['sourceCode']} → ${row['tableCode']}'),
                      subtitle: Text(
                        '${row['syncStatus'] == 'COMPLETED' ? 'Đã đồng bộ' : 'Đang chờ đồng bộ Kitchen'}\n${row['createdAtUtc']} · ${names[row['actorId']] ?? 'Chưa xác minh tên'}',
                      ),
                    ),
                  if (rows.isEmpty) const Text('Chưa có lịch sử chuyển bàn.'),
                ],
              ),
            ),
          ),
        );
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
                      503 => 'Backend chưa bật chức năng này.',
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
}
