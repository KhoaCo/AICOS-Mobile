import 'package:flutter/material.dart';
import '../models/authentication_models.dart';
import '../repositories/main_order_cancellation_repository.dart';
import '../services/main_backend_client.dart';
import '../widgets/common/crud_operation_pop_scope.dart';
import 'main_order_line_cancellation_screen.dart';

class MainOrderCancellationScreen extends StatefulWidget {
  const MainOrderCancellationScreen({required this.repository, super.key});
  final MainOrderCancellationRepository repository;
  @override
  State<MainOrderCancellationScreen> createState() => _CancellationState();
}

class _CancellationState extends State<MainOrderCancellationScreen> {
  final _reason = TextEditingController();
  bool _busy = false;
  String? _error;
  MainOrderCancellationRepository get repo => widget.repository;
  @override
  void initState() {
    super.initState();
    _reason.addListener(_changed);
    _run(repo.refresh);
  }

  void _changed() => setState(() {});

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
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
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

  Future<void> _openLineCancellation() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => MainOrderLineCancellationScreen(
          repository: repo.operations.orderLineCancellation(
            repo.orderId,
            repo.sessionId,
            repo.branchId,
          ),
        ),
      ),
    );
    if (mounted) await _run(repo.refresh);
  }

  Future<void> _confirm() async {
    final reason = _reason.text.trim();
    if (reason.length < 5 || reason.length > 250) {
      setState(() => _error = 'Nhập lý do từ 5–250 ký tự.');
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yêu cầu hủy cả đơn?'),
        content: const Text(
          'Chỉ hủy khi Bar chưa nhận, chưa pha và chưa có ly được nhận phục vụ. Chờ hệ thống xác nhận; thao tác không xóa lịch sử.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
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

  @override
  Widget build(BuildContext context) {
    final view = repo.view;
    final op = view?.operation;
    return CrudOperationPopScope(
      busy: _busy,
      uncertain: repo.uncertain,
      dirty: _reason.text.trim().isNotEmpty,
      child: Scaffold(
        appBar: AppBar(title: const Text('Hủy / kiểm tra hủy đơn')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (view != null) ...[
              Text(
                'Đơn ${view.code}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (op != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          op.label,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text('Lý do: ${op.reason}'),
                        if (op.active)
                          const Text(
                            'Không tự bỏ giữ phiếu khi mất mạng. Dùng kiểm tra lại để tiếp tục đối soát.',
                          ),
                      ],
                    ),
                  ),
                ),
              if (view.canRequest && !repo.uncertain) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _reason,
                  enabled: !_busy,
                  maxLength: 250,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Lý do hủy cả đơn',
                    border: OutlineInputBorder(),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _busy ? null : _confirm,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Yêu cầu hủy đơn'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const ValueKey('open-line-cancellation'),
                  onPressed: _busy ? null : _openLineCancellation,
                  icon: const Icon(Icons.remove_shopping_cart_outlined),
                  label: const Text('Hủy bớt món (giữ lại đơn)'),
                ),
              ] else if (op == null)
                const Text(
                  'Đơn không đủ điều kiện hủy trực tiếp. Đơn đã pha, đã giao hoặc CupV1 cần quy trình được Bar/quản lý phê duyệt.',
                ),
            ],
            const SizedBox(height: 12),
            if (repo.canRetry)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await repo.retry();
                        if (mounted) _reason.clear();
                      }),
                icon: const Icon(Icons.sync),
                label: const Text('Kiểm tra / tiếp tục yêu cầu cũ'),
              ),
            TextButton.icon(
              onPressed: _busy ? null : () => _run(repo.refresh),
              icon: const Icon(Icons.refresh),
              label: const Text('Tải lại trạng thái'),
            ),
          ],
        ),
      ),
    );
  }
}
