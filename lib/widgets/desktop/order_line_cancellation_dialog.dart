import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';
import '../../models/main_operations.dart';
import '../../repositories/main_order_line_cancellation_repository.dart';
import '../../services/main_backend_client.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Takes some drinks off a table order and keeps the order. The Backend decides whether it can be done (the Bar must not have taken the
/// order yet) and what the order and the amount become; this dialog sends the request the cashier wrote and reports what the Backend says.
///
/// It uses the phone's repository: one request key and body are kept until an answer comes, and a request without an answer can only be
/// checked or continued, never sent as a new one.
Future<void> showOrderLineCancellationDialog(
  BuildContext context, {
  required MainOrderLineCancellationRepository repository,
  required MainOrder order,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _LineCancellationDialog(repository: repository, order: order),
);

class _LineCancellationDialog extends StatefulWidget {
  const _LineCancellationDialog({
    required this.repository,
    required this.order,
  });
  final MainOrderLineCancellationRepository repository;
  final MainOrder order;

  @override
  State<_LineCancellationDialog> createState() =>
      _LineCancellationDialogState();
}

class _LineCancellationDialogState extends State<_LineCancellationDialog> {
  final _reason = TextEditingController();
  final _chosen = <String, int>{};
  bool _busy = false;
  String? _error;

  MainOrderLineCancellationRepository get repo => widget.repository;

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

  int get _chosenUnits => _chosen.values.fold(0, (a, b) => a + b);

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = repo.uncertain
              ? 'Chưa rõ kết quả. Kiểm tra lại đúng yêu cầu cũ; không gửi yêu cầu hủy bớt mới.'
              : error is MainBackendException &&
                    {404, 503}.contains(error.statusCode) &&
                    error.errorCode == null
              ? 'Hệ thống chưa cung cấp hoặc chưa bật hủy bớt món an toàn. Chưa hủy gì.'
              : error is AuthenticationException
              ? error.message
              : 'Chưa xác minh được kết quả hủy bớt. Vui lòng kiểm tra lại.',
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
        title: const Text('Yêu cầu hủy bớt món?'),
        content: Text(
          'Hủy $_chosenUnits ly khỏi đơn ${widget.order.code}; đơn vẫn giữ lại với các món còn lại. Chỉ làm được khi Bar chưa nhận đơn. Hệ thống là bên quyết định; thao tác không xóa lịch sử.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('lines-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Yêu cầu hủy bớt'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await _run(() async {
        await repo.cancel(Map.of(_chosen), reason);
        if (mounted) {
          _reason.clear();
          _chosen.clear();
        }
      });
    }
  }

  Future<void> _close() async {
    if (repo.uncertain) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Yêu cầu hủy bớt chưa có phản hồi'),
          content: const Text(
            'Chưa biết hệ thống đã nhận yêu cầu hay chưa. Đóng cửa sổ không hủy yêu cầu: mở lại để kiểm tra, đừng gửi yêu cầu mới.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Ở lại'),
            ),
            FilledButton(
              key: const Key('lines-leave'),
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
    final canWrite = view != null && view.canRequest && !repo.uncertain;
    final reasonOk = _reason.text.trim().length >= 5;
    final allChosen = view != null && _chosenUnits >= view.totalQuantity;
    return AlertDialog(
      title: Text('Hủy bớt món · ${widget.order.code}'),
      content: SizedBox(
        width: 440,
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
                  key: const Key('lines-operation'),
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
              if (view != null) ...[
                for (final item in view.items)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.quantity} × ${item.name}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (item.optionsText != null)
                                Text(
                                  item.optionsText!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              Text(
                                '${formatVnd(item.unitPrice)} / ly${item.reduced ? ' · đã hủy bớt từ ${item.originalQuantity}' : ''}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (canWrite) ...[
                          IconButton(
                            key: Key('lines-minus-${item.id}'),
                            tooltip: 'Bớt một ly hủy',
                            onPressed: _busy || (_chosen[item.id] ?? 0) == 0
                                ? null
                                : () => setState(
                                    () => _chosen[item.id] =
                                        (_chosen[item.id] ?? 0) - 1,
                                  ),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          SizedBox(
                            width: 24,
                            child: Text(
                              '${_chosen[item.id] ?? 0}',
                              key: Key('lines-count-${item.id}'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            key: Key('lines-plus-${item.id}'),
                            tooltip: 'Hủy thêm một ly',
                            onPressed:
                                _busy ||
                                    (_chosen[item.id] ?? 0) >= item.quantity
                                ? null
                                : () => setState(
                                    () => _chosen[item.id] =
                                        (_chosen[item.id] ?? 0) + 1,
                                  ),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
              if (canWrite) ...[
                const SizedBox(height: 6),
                if (allChosen)
                  const Text(
                    'Hủy tất cả các ly thì dùng "Hủy cả đơn".',
                    key: Key('lines-all-chosen'),
                    style: TextStyle(color: AppColors.error),
                  ),
                TextField(
                  key: const Key('lines-reason'),
                  controller: _reason,
                  enabled: !_busy,
                  maxLength: 250,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Lý do hủy bớt (5–250 ký tự)',
                    border: OutlineInputBorder(),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('lines-request'),
                    onPressed:
                        _busy || !reasonOk || _chosenUnits == 0 || allChosen
                        ? null
                        : _request,
                    icon: const Icon(Icons.remove_shopping_cart_outlined),
                    label: const Text('Yêu cầu hủy bớt'),
                  ),
                ),
              ] else if (view != null && op == null)
                const Text(
                  'Đơn không đủ điều kiện hủy bớt món. Đơn Bar đã nhận, đã pha hoặc chỉ còn một ly cần quy trình do Bar/quản lý duyệt.',
                  key: Key('lines-not-allowed'),
                ),
              if (repo.canRetry)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    key: const Key('lines-retry'),
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await repo.retry();
                            if (mounted) {
                              _reason.clear();
                              _chosen.clear();
                            }
                          }),
                    icon: const Icon(Icons.sync),
                    label: const Text('Kiểm tra / tiếp tục yêu cầu cũ'),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('lines-refresh'),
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
          key: const Key('lines-close'),
          onPressed: _busy ? null : _close,
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
