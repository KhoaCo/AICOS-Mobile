import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../repositories/main_session_discount_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/display_formatters.dart';
import '../widgets/billing/session_discount_form.dart';
import '../widgets/common/crud_operation_pop_scope.dart';

class MainSessionDiscountScreen extends StatefulWidget {
  const MainSessionDiscountScreen({required this.repository, super.key});
  final MainSessionDiscountRepository repository;
  @override
  State<MainSessionDiscountScreen> createState() => _DiscountState();
}

class _DiscountState extends State<MainSessionDiscountScreen> {
  MainSessionDiscountRepository get repo => widget.repository;
  bool _busy = false;
  bool _dirty = false;
  int _formVersion = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run(_read);
  }

  Future<void> _read() async {
    await repo.refresh();
    _dirty = false;
    _formVersion++;
  }

  Future<void> _reload() async {
    if (_busy) return;
    if (_dirty && !repo.uncertain) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => const CrudDiscardDialog(reloading: true),
      );
      if (confirmed != true || !mounted) return;
    }
    await _run(_read);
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
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = repo.uncertain
              ? 'Chưa rõ kết quả lưu. Không tạo yêu cầu mới; xác minh lại đúng yêu cầu cũ.'
              : error is MainBackendException &&
                    {404, 503}.contains(error.statusCode) &&
                    error.errorCode == null
              ? 'Hệ thống đang chạy chưa cung cấp hoặc chưa bật giảm giá thủ công. Chưa thay đổi hóa đơn.'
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
      builder: (context) => AlertDialog(
        title: Text(value == 0 ? 'Gỡ giảm giá?' : 'Áp dụng giảm giá?'),
        content: const Text(
          'Hệ thống sẽ tính lại và lưu lịch sử trên phiên này. Thao tác không thu tiền hoặc đóng phiên.',
        ),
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
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await repo.save(mode, value, reason);
      if (mounted) {
        setState(() => _dirty = false);
        _formVersion++;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hệ thống đã lưu giảm giá.')),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final view = repo.view;
    return CrudOperationPopScope(
      busy: _busy,
      dirty: _dirty,
      uncertain: repo.uncertain,
      child: Scaffold(
        appBar: AppBar(title: const Text('Giảm giá hóa đơn')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null) ...[
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
            ],
            if (view != null) ...[
              if (view.reviewRequired)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Bill đã thay đổi sau lần giảm giá trước. Kiểm tra và lưu lại mức giảm trước khi thu tiền.',
                  ),
                ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Bàn ${view.tableCode}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text('Tạm tính: ${formatVnd(view.subtotal)}'),
                      Text('Giảm hiện tại: ${formatVnd(view.discount)}'),
                      Text(
                        'Tổng thanh toán: ${formatVnd(view.total)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Text('Số tiền đã được hệ thống xác minh.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (!view.canEdit) Text(view.blockedMessage),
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
            const SizedBox(height: 16),
            if (repo.uncertain)
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await repo.retry();
                        _dirty = false;
                        _formVersion++;
                      }),
                child: const Text('Xác minh yêu cầu cũ'),
              ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _reload,
              icon: const Icon(Icons.refresh),
              label: const Text('Tải lại từ hệ thống'),
            ),
          ],
        ),
      ),
    );
  }
}
