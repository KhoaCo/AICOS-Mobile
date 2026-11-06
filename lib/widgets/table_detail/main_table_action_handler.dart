import 'package:flutter/material.dart';
import '../../models/authentication_models.dart';
import '../../repositories/main_operations_repository.dart';
import '../../repositories/main_table_detail_repository.dart';
import 'table_detail_app_bar.dart';
import 'table_target_sheet.dart';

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
    VoidCallback onTransferred,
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
      if (action == TableDetailMenuAction.moveTable) {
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
        await source.transferTableSession(session, details.diningTable, target);
        if (context.mounted) onTransferred();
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
              error is AuthenticationException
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
