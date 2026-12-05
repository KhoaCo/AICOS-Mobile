import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../repositories/customer/main_engage_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../utils/telex_input_formatter.dart';

/// Rate received orders, like the website's "Đánh giá đơn hàng": orders waiting for a rating first, then the ratings already sent with the
/// shop's reply.
class CustomerFeedbackScreen extends StatefulWidget {
  const CustomerFeedbackScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<CustomerFeedbackScreen> createState() => _CustomerFeedbackScreenState();
}

class _CustomerFeedbackScreenState extends State<CustomerFeedbackScreen> {
  List<FeedbackPendingOrder>? _pending;
  List<SentFeedback>? _sent;
  String? _error;

  MainEngageRepository get _repo => widget.hub.engage!;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final result = await _repo.feedback();
      if (!mounted) return;
      setState(() {
        _pending = result.pending;
        _sent = result.sent;
      });
    } on CustomerApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pending, sent = _sent;
    return Scaffold(
      appBar: AppBar(title: const Text('Đánh giá đơn hàng')),
      body: SafeArea(
        child: _error != null && pending == null
            ? CustomerErrorView(message: _error!, onRetry: _load)
            : pending == null || sent == null
            ? const CustomerLoadingView()
            : CustomerContentBox(
                maxWidth: 680,
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      const _Heading('Chờ đánh giá'),
                      if (pending.isEmpty)
                        const _Muted(
                          'Không có đơn nào cần đánh giá. Đơn đã nhận và đã thanh toán sẽ xuất hiện ở đây.',
                        ),
                      for (final order in pending)
                        _FeedbackForm(
                          key: ValueKey('feedback-form-${order.id}'),
                          order: order,
                          repo: _repo,
                          onSent: () {
                            showCustomerMessage(
                              context,
                              'Cảm ơn bạn đã đánh giá.',
                            );
                            _load();
                          },
                        ),
                      const SizedBox(height: 20),
                      const _Heading('Đã gửi'),
                      if (sent.isEmpty)
                        const _Muted('Bạn chưa gửi đánh giá nào.'),
                      for (final f in sent) _SentCard(feedback: f),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        color: AppColors.primary,
        fontSize: 16,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(color: AppColors.outline, fontSize: 13),
    ),
  );
}

class _Stars extends StatelessWidget {
  const _Stars({required this.value, this.onChanged, this.size = 30});
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var n = 1; n <= 5; n++)
        onChanged == null
            ? Icon(
                n <= value ? Icons.star : Icons.star_border,
                color: AppColors.secondary,
                size: size,
              )
            : IconButton(
                key: ValueKey('star-$n'),
                tooltip: '$n sao',
                onPressed: () => onChanged!(n),
                icon: Icon(
                  n <= value ? Icons.star : Icons.star_border,
                  color: AppColors.secondary,
                  size: size,
                ),
              ),
    ],
  );
}

String _when(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class _FeedbackForm extends StatefulWidget {
  const _FeedbackForm({
    required this.order,
    required this.repo,
    required this.onSent,
    super.key,
  });
  final FeedbackPendingOrder order;
  final MainEngageRepository repo;
  final VoidCallback onSent;

  @override
  State<_FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends State<_FeedbackForm> {
  final _comment = TextEditingController();
  var _rating = 0;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || _rating == 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.sendFeedback(
        orderId: widget.order.id,
        rating: _rating,
        comment: _comment.text,
      );
      if (mounted) widget.onSent();
    } on CustomerApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              order.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              [
                order.code,
                if (order.total > 0) formatVnd(order.total),
                _when(order.at),
              ].where((s) => s.isNotEmpty).join(' · '),
              style: const TextStyle(color: AppColors.outline, fontSize: 12),
            ),
            const SizedBox(height: 6),
            _Stars(
              value: _rating,
              onChanged: _busy ? null : (n) => setState(() => _rating = n),
            ),
            TextField(
              key: ValueKey('feedback-comment-${order.id}'),
              inputFormatters: const [TelexInputFormatter()],
              controller: _comment,
              enabled: !_busy,
              maxLength: 500,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Góp ý thêm (không bắt buộc)',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ),
            FilledButton(
              key: ValueKey('feedback-send-${order.id}'),
              onPressed: _busy || _rating == 0 ? null : _send,
              child: Text(
                _busy
                    ? 'Đang gửi…'
                    : _rating == 0
                    ? 'Chọn số sao'
                    : 'Gửi đánh giá',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SentCard extends StatelessWidget {
  const _SentCard({required this.feedback});
  final SentFeedback feedback;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 10),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  feedback.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                _when(feedback.at),
                style: const TextStyle(color: AppColors.outline, fontSize: 11),
              ),
            ],
          ),
          _Stars(value: feedback.rating, size: 20),
          if (feedback.comment.isNotEmpty)
            Text(feedback.comment, style: const TextStyle(fontSize: 13)),
          if (feedback.reply != null)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.secondaryFixed,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quán trả lời${feedback.repliedAt == null ? '' : ' · ${_when(feedback.repliedAt)}'}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(feedback.reply!, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
