import 'package:flutter/material.dart';
import '../../models/main_operations.dart';

class TableTransferPendingDialog extends StatefulWidget {
  const TableTransferPendingDialog({
    required this.check,
    required this.sessionId,
    required this.targetId,
    this.branchId,
    this.operationId,
    this.acknowledged = true,
    super.key,
  });
  final Future<JsonObject> Function() check;
  final String sessionId, targetId;
  final String? branchId, operationId;
  final bool acknowledged;
  @override
  State<TableTransferPendingDialog> createState() => _PendingState();
}

class _PendingState extends State<TableTransferPendingDialog> {
  bool _busy = false;
  late bool _acknowledged = widget.acknowledged;
  String? _message;
  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final row = await widget.check();
      if (row['sessionId'] != widget.sessionId ||
          row['tableId'] != widget.targetId ||
          widget.branchId != null &&
              row['branchId'] != null &&
              row['branchId'] != widget.branchId ||
          widget.operationId != null &&
              (row['id'] ?? row['operationId']) != widget.operationId ||
          !{'COMPLETED', 'PENDING_SYNC'}.contains(row['syncStatus'])) {
        throw const FormatException('Scope mismatch');
      }
      if (!mounted) return;
      if (row['syncStatus'] == 'COMPLETED') {
        Navigator.pop(context, true);
        return;
      }
      setState(() {
        _acknowledged = true;
        _message =
            'Kitchen chưa xác nhận. Hệ thống sẽ tiếp tục đồng bộ; không tạo yêu cầu chuyển mới.';
      });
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
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(
        _acknowledged ? 'Đang đồng bộ chuyển bàn' : 'Chưa xác minh chuyển bàn',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _acknowledged
                  ? 'Vị trí phiên đã lưu; chưa xác nhận Kitchen hoàn tất. Thao tác này không tạo lại Order hoặc thu tiền.'
                  : 'Mất phản hồi nên chưa biết phiên đã chuyển hay chưa. Kiểm tra đúng yêu cầu cũ, không tạo lại đơn hoặc chuyển sang bàn khác.',
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null) Text(_message!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Đóng thông báo'),
        ),
        FilledButton(
          onPressed: _busy ? null : _check,
          child: Text(
            _acknowledged ? 'Kiểm tra đồng bộ' : 'Xác minh yêu cầu cũ',
          ),
        ),
      ],
    ),
  );
}
