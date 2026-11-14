import 'package:flutter/material.dart';
import '../../models/main_operations.dart';

class TableTransferPendingDialog extends StatefulWidget {
  const TableTransferPendingDialog({
    required this.check,
    required this.sessionId,
    required this.targetId,
    super.key,
  });
  final Future<JsonObject> Function() check;
  final String sessionId, targetId;
  @override
  State<TableTransferPendingDialog> createState() => _PendingState();
}

class _PendingState extends State<TableTransferPendingDialog> {
  bool _busy = false;
  String? _message;
  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      final row = await widget.check();
      if (row['sessionId'] != widget.sessionId ||
          row['tableId'] != widget.targetId) {
        throw const FormatException('Scope mismatch');
      }
      if (!mounted) return;
      if (row['syncStatus'] == 'COMPLETED') {
        Navigator.pop(context, true);
        return;
      }
      setState(
        () => _message =
            'Kitchen chưa xác nhận. Backend sẽ tiếp tục đồng bộ; không tạo yêu cầu chuyển mới.',
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Chưa kiểm tra được trạng thái. Không tự chuyển ngược hoặc gửi sang bàn khác.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Đang đồng bộ chuyển bàn'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Vị trí phiên đã lưu; chưa xác nhận Kitchen hoàn tất. Thao tác này không tạo lại Order hoặc thu tiền.',
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_message != null) Text(_message!),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context, false),
        child: const Text('Đóng thông báo'),
      ),
      FilledButton(
        onPressed: _busy ? null : _check,
        child: const Text('Kiểm tra đồng bộ'),
      ),
    ],
  );
}
