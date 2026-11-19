import 'package:flutter/material.dart';

import '../../models/customer_order.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// Cancel an order the bar has not started. A paid order needs a reason and the bank account the refund goes to;
/// the branch manager transfers it and approves. Pops a [CancelRequest].
class CancelOrderSheet extends StatefulWidget {
  const CancelOrderSheet({required this.order, super.key});

  final CustomerOrder order;

  @override
  State<CancelOrderSheet> createState() => _CancelOrderSheetState();
}

class _CancelOrderSheetState extends State<CancelOrderSheet> {
  static const _reasons = [
    'Đổi ý, không dùng nữa',
    'Đặt nhầm món',
    'Không kịp đến lấy',
    'Lý do khác',
  ];
  static const _banks = [
    'Vietcombank',
    'Techcombank',
    'MB Bank',
    'ACB',
    'BIDV',
    'VietinBank',
    'Sacombank',
    'TPBank',
  ];

  String? _reason;
  final _other = TextEditingController();
  final _bank = TextEditingController();
  final _account = TextEditingController();
  final _holder = TextEditingController();

  bool get _paid => widget.order.paymentStatus == CustomerPaymentStatus.paid;

  @override
  void dispose() {
    for (final c in [_other, _bank, _account, _holder]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _reasonText =>
      _reason == 'Lý do khác' ? _other.text.trim() : (_reason ?? '');

  bool get _valid =>
      _reasonText.isNotEmpty &&
      (!_paid ||
          (_bank.text.trim().isNotEmpty &&
              RegExp(r'^\d{6,20}$').hasMatch(_account.text.trim()) &&
              _holder.text.trim().length >= 2));

  InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    isDense: true,
    filled: true,
    fillColor: AppColors.surfaceContainerLowest,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Hủy đơn ${widget.order.shortCode}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              _paid
                  ? 'Đơn đã thanh toán ${formatVnd(widget.order.total)}. Đơn được hủy ngay; tiền hoàn theo chính sách hủy của quán sẽ được quản lý chi nhánh duyệt và chuyển khoản về tài khoản dưới đây.'
                  : 'Đơn chưa thanh toán sẽ được hủy ngay.',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in _reasons)
                  ChoiceChip(
                    label: Text(r),
                    selected: _reason == r,
                    onSelected: (_) => setState(() => _reason = r),
                  ),
              ],
            ),
            if (_reason == 'Lý do khác') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _other,
                onChanged: (_) => setState(() {}),
                decoration: _field('Lý do'),
              ),
            ],
            if (_paid) ...[
              const SizedBox(height: 14),
              const Text(
                'Tài khoản nhận tiền hoàn',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Autocomplete<String>(
                optionsBuilder: (v) => _banks.where(
                  (b) => b.toLowerCase().contains(v.text.toLowerCase()),
                ),
                onSelected: (v) => setState(() => _bank.text = v),
                fieldViewBuilder: (context, controller, focus, onSubmit) =>
                    TextField(
                      controller: controller,
                      focusNode: focus,
                      onChanged: (v) => setState(() => _bank.text = v),
                      decoration: _field('Ngân hàng'),
                    ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _account,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: _field('Số tài khoản'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _holder,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {}),
                decoration: _field('Tên chủ tài khoản'),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('cancel-confirm'),
              onPressed: _valid
                  ? () => Navigator.pop(
                      context,
                      CancelRequest(
                        reason: _reasonText,
                        bankName: _paid ? _bank.text.trim() : null,
                        bankAccountNumber: _paid ? _account.text.trim() : null,
                        bankAccountHolder: _paid
                            ? _holder.text.trim().toUpperCase()
                            : null,
                      ),
                    )
                  : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Xác nhận hủy đơn'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Giữ đơn'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stars and a comment for a finished order. Pops `(stars, comment)`.
class RateOrderSheet extends StatefulWidget {
  const RateOrderSheet({required this.order, super.key});

  final CustomerOrder order;

  @override
  State<RateOrderSheet> createState() => _RateOrderSheetState();
}

class _RateOrderSheetState extends State<RateOrderSheet> {
  var _stars = 5;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      12,
      20,
      20 + MediaQuery.of(context).viewInsets.bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Đánh giá ${widget.order.title}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                onPressed: () => setState(() => _stars = i),
                icon: Icon(
                  i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: AppColors.secondary,
                  size: 36,
                ),
              ),
          ],
        ),
        TextField(
          controller: _comment,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'Góp ý cho quán (không bắt buộc)',
            filled: true,
            fillColor: AppColors.surfaceContainerLowest,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, (_stars, _comment.text.trim())),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryContainer,
            minimumSize: const Size.fromHeight(48),
          ),
          child: const Text('Gửi đánh giá'),
        ),
      ],
    ),
  );
}
