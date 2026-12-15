import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';
import '../../repositories/main_session_discount_repository.dart';
import '../../services/main_backend_client.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../billing/session_discount_form.dart';
import 'desktop_state_views.dart';

/// Sets, replaces or removes the manual discount of a table's session, or (with [orderCode]) of one takeaway or counter order. The Backend
/// decides whether the bill can still be discounted and what it becomes; this dialog sends what the cashier wrote and reports what the
/// Backend says.
///
/// It uses the phone's repository and form: one request key and body are kept until an answer comes, a request without an answer can only
/// be checked again (never sent as a new one), and the amounts shown are always read back from the Backend.
Future<void> showSessionDiscountDialog(
  BuildContext context, {
  required MainSessionDiscountRepository repository,
  String? tableCode,
  String? orderCode,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _SessionDiscountDialog(
    repository: repository,
    tableCode: tableCode,
    orderCode: orderCode,
  ),
);

class _SessionDiscountDialog extends StatefulWidget {
  const _SessionDiscountDialog({
    required this.repository,
    this.tableCode,
    this.orderCode,
  }) : assert((tableCode == null) != (orderCode == null));
  final MainSessionDiscountRepository repository;
  final String? tableCode, orderCode;

  /// "Bàn A01" or "Đơn TA-001".
  String get subject => orderCode != null ? 'Đơn $orderCode' : 'Bàn $tableCode';

  @override
  State<_SessionDiscountDialog> createState() => _SessionDiscountDialogState();
}

class _SessionDiscountDialogState extends State<_SessionDiscountDialog> {
  bool _busy = false;
  bool _dirty = false;
  int _formVersion = 0;
  String? _error;
  String? _notice;

  MainSessionDiscountRepository get repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _run(repo.refresh);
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
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = repo.uncertain
              ? 'Chưa rõ kết quả lưu. Không tạo yêu cầu mới; xác minh lại đúng yêu cầu cũ.'
              : error is MainBackendException &&
                    {404, 503}.contains(error.statusCode) &&
                    error.errorCode == null
              ? 'Hệ thống chưa cung cấp hoặc chưa bật giảm giá thủ công. Chưa thay đổi hóa đơn.'
              : error is AuthenticationException
              ? error.message
              : 'Chưa xác minh được giảm giá. Vui lòng tải lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String mode, num value, String reason) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(value == 0 ? 'Gỡ giảm giá?' : 'Áp dụng giảm giá?'),
        content: Text(
          widget.orderCode != null
              ? '${widget.subject}. Hệ thống sẽ tính lại và lưu lịch sử trên đơn này. Thao tác không thu tiền.'
              : '${widget.subject}. Hệ thống sẽ tính lại và lưu lịch sử trên phiên này. Thao tác không thu tiền hoặc đóng phiên.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('discount-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await repo.save(mode, value, reason);
      if (mounted) {
        setState(() {
          _dirty = false;
          _notice = 'Hệ thống đã lưu giảm giá.';
        });
        _formVersion++;
      }
    });
  }

  Future<void> _close() async {
    if (repo.uncertain) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Yêu cầu giảm giá chưa có phản hồi'),
          content: const Text(
            'Chưa biết hệ thống đã lưu giảm giá hay chưa. Đóng cửa sổ không hủy yêu cầu: mở lại để xác minh, đừng gửi yêu cầu mới.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Ở lại'),
            ),
            FilledButton(
              key: const Key('discount-leave'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    } else if (_dirty) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Bỏ thay đổi chưa lưu?'),
          content: const Text('Mức giảm và lý do bạn nhập sẽ mất.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Ở lại'),
            ),
            FilledButton(
              key: const Key('discount-discard'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Bỏ'),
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
    return AlertDialog(
      title: Text('Giảm giá · ${widget.subject}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                DesktopBanner(
                  message: _error!,
                  isError: true,
                  onClose: () => setState(() => _error = null),
                ),
              if (_notice != null && _error == null)
                DesktopBanner(
                  message: _notice!,
                  onClose: () => setState(() => _notice = null),
                ),
              if (view != null) ...[
                if (view.reviewRequired)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Bill đã thay đổi sau lần giảm giá trước. Kiểm tra và lưu lại mức giảm trước khi thu tiền.',
                      key: Key('discount-review'),
                    ),
                  ),
                Container(
                  key: const Key('discount-amounts'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tạm tính: ${formatVnd(view.subtotal)}'),
                      Text('Giảm hiện tại: ${formatVnd(view.discount)}'),
                      Text(
                        'Tổng thanh toán: ${formatVnd(view.total)}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const Text(
                        'Số tiền đã được hệ thống xác minh.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (!view.canEdit) ...[
                  Text(view.blockedMessage, key: const Key('discount-blocked')),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      widget.orderCode != null
                          ? 'Muốn giảm giá: đơn chưa được thu tiền và không có QR đang chờ. Nếu đã tạo QR, hủy QR ở chi tiết đơn rồi giảm giá.'
                          : 'Muốn giảm giá: bill chưa được thu tiền và không có QR đang chờ. Nếu đã tạo QR, hủy QR ở chi tiết bàn rồi giảm giá.',
                      key: const Key('discount-hint'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                if (view.canEdit && !repo.uncertain && _error == null)
                  SessionDiscountForm(
                    key: ValueKey((view.revision, _formVersion)),
                    view: view,
                    enabled: !_busy,
                    onChanged: () {
                      if (!_dirty) setState(() => _dirty = true);
                    },
                    onSubmit: _save,
                  ),
              ],
              if (repo.uncertain)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton(
                    key: const Key('discount-retry'),
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await repo.retry();
                            _dirty = false;
                            _formVersion++;
                          }),
                    child: const Text('Xác minh yêu cầu cũ'),
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('discount-refresh'),
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          await repo.refresh();
                        }),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Tải lại từ hệ thống'),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('discount-close'),
          onPressed: _busy ? null : _close,
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
