import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';
import '../../models/main_operations.dart';
import '../../repositories/main_order_cancellation_repository.dart';
import '../../repositories/main_order_line_cancellation_repository.dart';
import '../../services/main_backend_client.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'order_line_cancellation_dialog.dart';

/// Asks the Backend to cancel a whole table order, or shows where an earlier request stands. The Backend decides whether the order can
/// be cancelled (Bar must not have taken it yet); this dialog only sends the request the cashier wrote and reports what the Backend says.
///
/// It uses the phone's repository: one request key and body are kept until an answer comes, a request without an answer can only be
/// checked or continued (never sent as a new one), and after a restart the Backend's own record of the request is read first.
Future<void> showOrderCancellationDialog(
  BuildContext context, {
  required MainOrderCancellationRepository repository,
  required MainOrderLineCancellationRepository lineRepository,
  required MainOrder order,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _OrderCancellationDialog(
    repository: repository,
    lineRepository: lineRepository,
    order: order,
  ),
);

class _OrderCancellationDialog extends StatefulWidget {
  const _OrderCancellationDialog({
    required this.repository,
    required this.lineRepository,
    required this.order,
  });
  final MainOrderCancellationRepository repository;
  final MainOrderLineCancellationRepository lineRepository;
  final MainOrder order;

  @override
  State<_OrderCancellationDialog> createState() =>
      _OrderCancellationDialogState();
}

class _OrderCancellationDialogState extends State<_OrderCancellationDialog> {
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;

  MainOrderCancellationRepository get repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
    _run(repo.refresh);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = repo.uncertain
              ? 'Chưa rõ kết quả. Kiểm tra lại đúng yêu cầu cũ; không gửi yêu cầu hủy mới.'
              : error is MainBackendException &&
                    {404, 503}.contains(error.statusCode) &&
                    error.errorCode == null
              ? 'Hệ thống chưa cung cấp hoặc chưa bật hủy đơn an toàn. Chưa xác nhận hủy đơn.'
              : error is AuthenticationException
              ? error.message
              : 'Chưa xác minh được kết quả hủy. Vui lòng kiểm tra lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request() async {
    final reason = _reason.text.trim();
    if (reason.length < 5 || reason.length > 250) {
      setState(() => _error = 'Nhập lý do từ 5–250 ký tự.');
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yêu cầu hủy cả đơn?'),
        content: Text(
          'Đơn ${widget.order.code}. Chỉ hủy khi Bar chưa nhận, chưa pha và chưa có ly được nhận phục vụ. Hệ thống là bên quyết định; thao tác không xóa lịch sử.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('cancel-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yêu cầu hủy'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await _run(() async {
        await repo.cancel(reason);
        if (mounted) _reason.clear();
      });
    }
  }

  Future<void> _openLines() async {
    await showOrderLineCancellationDialog(
      context,
      repository: widget.lineRepository,
      order: widget.order,
    );
    if (mounted) await _run(repo.refresh);
  }

  Future<void> _close() async {
    if (repo.uncertain) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Yêu cầu hủy chưa có phản hồi'),
          content: const Text(
            'Chưa biết hệ thống đã nhận yêu cầu hủy hay chưa. Đóng cửa sổ này không hủy yêu cầu: mở lại để kiểm tra, đừng gửi yêu cầu hủy mới.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Ở lại'),
            ),
            FilledButton(
              key: const Key('cancel-leave'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final view = repo.view;
    final op = view?.operation;
    final reasonLength = _reason.text.trim().length;
    return AlertDialog(
      title: Text('Hủy đơn ${widget.order.code}'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                DesktopBanner(
                  message: _error!,
                  isError: true,
                  onClose: () => setState(() => _error = null),
                ),
              if (op != null)
                Container(
                  key: const Key('cancel-operation'),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        op.label,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text('Lý do: ${op.reason}'),
                      if (op.active)
                        const Text(
                          'Không tự bỏ giữ phiếu khi mất mạng. Dùng "Kiểm tra / tiếp tục" để đối soát tiếp.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              if (view != null && view.canRequest && !repo.uncertain) ...[
                TextField(
                  key: const Key('cancel-reason'),
                  controller: _reason,
                  enabled: !_busy,
                  maxLength: 250,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Lý do hủy cả đơn (5–250 ký tự)',
                    border: OutlineInputBorder(),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('cancel-request'),
                    onPressed: _busy || reasonLength < 5 ? null : _request,
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Yêu cầu hủy đơn'),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('cancel-lines-open'),
                    onPressed: _busy ? null : _openLines,
                    icon: const Icon(Icons.remove_shopping_cart_outlined),
                    label: const Text('Hủy bớt món (giữ lại đơn)'),
                  ),
                ),
              ] else if (view != null && op == null)
                const Text(
                  'Đơn không đủ điều kiện hủy trực tiếp. Đơn đã pha, đã giao hoặc phục vụ từng ly cần quy trình do Bar/quản lý duyệt.',
                  key: Key('cancel-not-allowed'),
                ),
              if (repo.canRetry)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    key: const Key('cancel-retry'),
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await repo.retry();
                            if (mounted) _reason.clear();
                          }),
                    icon: const Icon(Icons.sync),
                    label: const Text('Kiểm tra / tiếp tục yêu cầu cũ'),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('cancel-refresh'),
                  onPressed: _busy ? null : () => _run(repo.refresh),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Tải lại trạng thái'),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('cancel-close'),
          onPressed: _busy ? null : _close,
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
