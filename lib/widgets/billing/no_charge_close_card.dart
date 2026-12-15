import 'package:flutter/material.dart';

import '../../models/authentication_models.dart';
import '../../models/session_no_charge_close.dart';
import '../../repositories/main_session_bill_repository.dart';
import '../../services/main_backend_client.dart';

const _reasonPresets = ['Khách đổi ý', 'Nhầm đơn hoặc đơn thử', 'Khách rời đi'];

/// Offers "close without charge" only when Backend says every round was cancelled and no money was ever recorded.
/// It never creates a payment and never hides a refusal: the Backend verdict is the only permission.
class NoChargeCloseCard extends StatefulWidget {
  const NoChargeCloseCard({
    required this.payments,
    required this.onClosed,
    super.key,
  });
  final MainSessionBillRepository payments;
  final VoidCallback onClosed;

  @override
  State<NoChargeCloseCard> createState() => _NoChargeCloseCardState();
}

class _NoChargeCloseCardState extends State<NoChargeCloseCard> {
  SessionNoChargeClose? _view;
  bool _busy = false, _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.payments.addListener(_onBillChanged);
    _load();
  }

  @override
  void dispose() {
    widget.payments.removeListener(_onBillChanged);
    super.dispose();
  }

  void _onBillChanged() {
    if (!widget.payments.loading && !_busy) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final result = await widget.payments.operations.noChargeClose(
        widget.payments.sessionId,
        widget.payments.branchId,
      );
      if (mounted) setState(() => _view = result);
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (_) {
      // Unknown state is shown as "not available": never offer a close we could not verify.
      if (mounted) setState(() => _view = null);
    } finally {
      _loading = false;
    }
  }

  Future<String?> _askReason() => showDialog<String>(
    context: context,
    builder: (_) => const _ReasonDialog(),
  );

  Future<void> _close() async {
    if (_busy) return;
    final reason = await _askReason();
    if (reason == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.payments.operations.closeNoCharge(
        widget.payments.sessionId,
        widget.payments.branchId,
        reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã đóng phiên không thu tiền.')),
      );
      widget.onClosed();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } on MainBackendException catch (e) {
      // MainBackendException is an AuthenticationException: it must be caught first.
      if (mounted) {
        setState(
          () => _error = e.errorCode == null
              ? 'Hệ thống chưa xác nhận đóng phiên. Chưa thay đổi gì.'
              : 'Hệ thống từ chối đóng phiên không thu tiền. Tải lại để xem lý do.',
        );
      }
    } on AuthenticationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Chưa rõ kết quả. Tải lại trước khi thử lại; không có khoản thu nào được tạo.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    if (view == null || !view.eligible) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Phiên ${view.tableCode} không còn khoản phải thu',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Mọi đơn đã hủy và chưa có thanh toán nào. Đóng phiên không tạo hóa đơn hay khoản thu.',
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _close,
              icon: const Icon(Icons.lock_outline),
              label: const Text('Đóng phiên không thu tiền'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog();
  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text.trim();
    return AlertDialog(
      title: const Text('Đóng phiên không thu tiền?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hệ thống kiểm tra lại toàn bộ trước khi đóng. Không tạo thanh toán 0đ.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final reason in _reasonPresets)
                  ChoiceChip(
                    label: Text(reason),
                    selected: text == reason,
                    onSelected: (_) =>
                        setState(() => _controller.text = reason),
                  ),
              ],
            ),
            TextField(
              controller: _controller,
              maxLength: 250,
              minLines: 1,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Lý do đóng phiên'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Quay lại'),
        ),
        FilledButton(
          onPressed: text.length < 5
              ? null
              : () => Navigator.pop(context, text),
          child: const Text('Xác nhận đóng'),
        ),
      ],
    );
  }
}
