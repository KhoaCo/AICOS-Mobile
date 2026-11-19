import 'package:flutter/material.dart';

import '../../controllers/customer_cart_controller.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// "Có mã giảm giá?": checks the code against the cart amount and shows the discount (members only).
class CustomerVoucherField extends StatefulWidget {
  const CustomerVoucherField({
    required this.cart,
    required this.repository,
    super.key,
  });

  final CustomerCartController cart;
  final CustomerRepository repository;

  @override
  State<CustomerVoucherField> createState() => _CustomerVoucherFieldState();
}

class _CustomerVoucherFieldState extends State<CustomerVoucherField> {
  final _code = TextEditingController();
  var _open = false;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final discount = await widget.repository.validateVoucher(
        code,
        widget.cart.subtotal,
      );
      widget.cart.applyVoucher(code, discount);
    } on CustomerException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final applied = widget.cart.voucherCode;
    if (applied != null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.tertiaryFixed,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.local_offer, size: 18, color: AppColors.tertiary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$applied · giảm ${formatVnd(widget.cart.discount)}',
                style: const TextStyle(
                  color: AppColors.tertiary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: widget.cart.removeVoucher,
              child: const Text('Bỏ mã'),
            ),
          ],
        ),
      );
    }
    if (!_open) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _open = true),
          icon: const Icon(Icons.local_offer_outlined, size: 18),
          label: const Text('Có mã giảm giá?'),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: 'Nhập mã, ví dụ CHAOBAN20',
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => _apply(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _busy ? null : _apply,
              child: Text(_busy ? '...' : 'Áp dụng'),
            ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),
      ],
    );
  }
}
