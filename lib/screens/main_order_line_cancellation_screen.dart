import 'package:flutter/material.dart';
import '../models/authentication_models.dart';
import '../models/order_cancellation.dart';
import '../models/order_line_cancellation.dart';
import '../repositories/main_order_line_cancellation_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/display_formatters.dart';
import '../widgets/common/crud_operation_pop_scope.dart';

/// Cancel part of an order before the Bar accepts it. Nothing is removed on the phone: the screen shows the
/// result only after Backend confirms, and a lost answer is checked again against the same request.
class MainOrderLineCancellationScreen extends StatefulWidget {
  const MainOrderLineCancellationScreen({required this.repository, super.key});
  final MainOrderLineCancellationRepository repository;
  @override
  State<MainOrderLineCancellationScreen> createState() => _LineState();
}

class _LineState extends State<MainOrderLineCancellationScreen> {
  static const _reasonPresets = ['Khách đổi ý', 'Nhầm món', 'Hết nguyên liệu'];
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

  int get _chosenTotal => _chosen.values.fold(0, (sum, q) => sum + q);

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
              ? 'Hệ thống chưa bật hủy bớt món. Chưa hủy gì.'
              : error is MainBackendException && error.statusCode == 409
              ? 'Đơn đã thay đổi hoặc Bar đã nhận. Tải lại rồi chọn lại.'
              : error is AuthenticationException
              ? error.message
              : 'Chưa xác minh được kết quả hủy. Vui lòng kiểm tra lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _step(LineCancellationItem item, int delta) {
    final next = ((_chosen[item.id] ?? 0) + delta).clamp(0, item.quantity);
    setState(() {
      if (next == 0) {
        _chosen.remove(item.id);
      } else {
        _chosen[item.id] = next;
      }
    });
  }

  Future<void> _confirm(LineCancellationView view) async {
    final reason = _reason.text.trim();
    if (_chosenTotal == 0) {
      setState(() => _error = 'Chọn ít nhất một món để hủy bớt.');
      return;
    }
    if (_chosenTotal >= view.totalQuantity) {
      setState(() => _error = 'Hủy tất cả món thì dùng "Hủy cả đơn".');
      return;
    }
    if (reason.length < 5 || reason.length > 250) {
      setState(() => _error = 'Nhập lý do từ 5–250 ký tự.');
      return;
    }
    final summary = [
      for (final item in view.items)
        if ((_chosen[item.id] ?? 0) > 0) '${_chosen[item.id]} × ${item.name}',
    ].join('\n');
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy bớt các món này?'),
        content: Text(
          '$summary\n\nChỉ hủy được khi Bar chưa nhận hoặc pha. Số tiền cần thu giảm theo; chờ hệ thống xác nhận.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const ValueKey('line-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hủy bớt'),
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

  @override
  Widget build(BuildContext context) {
    final view = repo.view;
    final op = view?.operation;
    return CrudOperationPopScope(
      busy: _busy,
      uncertain: repo.uncertain,
      dirty: _chosen.isNotEmpty || _reason.text.trim().isNotEmpty,
      child: Scaffold(
        appBar: AppBar(title: const Text('Hủy bớt món')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _error!,
                  key: const ValueKey('line-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (view != null) ...[
              Text(
                'Đơn ${view.code}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text(
                'Chỉ hủy món Bar chưa nhận. Muốn hủy tất cả món, dùng "Hủy cả đơn".',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              if (op != null) _OperationCard(op: op),
              for (final item in view.items)
                _ItemRow(
                  item: item,
                  chosen: _chosen[item.id] ?? 0,
                  enabled: view.canRequest && !_busy && !repo.uncertain,
                  onStep: (d) => _step(item, d),
                ),
              if (view.canRequest && !repo.uncertain) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final preset in _reasonPresets)
                      ActionChip(
                        label: Text(preset),
                        onPressed: _busy
                            ? null
                            : () => setState(() => _reason.text = preset),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('line-reason'),
                  controller: _reason,
                  enabled: !_busy,
                  maxLength: 250,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Lý do hủy bớt món',
                    border: OutlineInputBorder(),
                  ),
                ),
                FilledButton.icon(
                  key: const ValueKey('line-submit'),
                  onPressed: _busy || _chosenTotal == 0
                      ? null
                      : () => _confirm(view),
                  icon: const Icon(Icons.remove_shopping_cart_outlined),
                  label: Text(
                    _chosenTotal == 0
                        ? 'Chọn món cần hủy'
                        : 'Hủy bớt $_chosenTotal món',
                  ),
                ),
              ] else if (op == null)
                Text(
                  view.reasonCode == 'order.cancel_all_lines_use_order_cancel'
                      ? 'Đơn chỉ còn một món. Muốn hủy, dùng "Hủy cả đơn".'
                      : 'Đơn không đủ điều kiện hủy bớt. Bar đã nhận, đã pha, đã trả hoặc đang có khuyến mãi cần quy trình riêng.',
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

class _OperationCard extends StatelessWidget {
  const _OperationCard({required this.op});
  final OrderCancellationOperation op;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            op.label,
            key: const ValueKey('line-op-label'),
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
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.chosen,
    required this.enabled,
    required this.onStep,
  });
  final LineCancellationItem item;
  final int chosen;
  final bool enabled;
  final void Function(int) onStep;

  @override
  Widget build(BuildContext context) {
    final detail = [
      if (item.optionsText != null) item.optionsText!,
      if (item.note != null) item.note!,
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (detail.isNotEmpty)
                    Text(detail, style: const TextStyle(fontSize: 11)),
                  Text(
                    item.reduced
                        ? 'Còn ${item.quantity} (đã hủy bớt từ ${item.originalQuantity}) · ${formatVnd(item.unitPrice)}'
                        : 'Còn ${item.quantity} · ${formatVnd(item.unitPrice)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('line-minus-${item.id}'),
              tooltip: 'Bớt 1',
              onPressed: enabled && chosen > 0 ? () => onStep(-1) : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            SizedBox(
              width: 28,
              child: Text(
                '$chosen',
                key: ValueKey('line-count-${item.id}'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              key: ValueKey('line-plus-${item.id}'),
              tooltip: 'Hủy thêm 1',
              onPressed: enabled && chosen < item.quantity
                  ? () => onStep(1)
                  : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
      ),
    );
  }
}
