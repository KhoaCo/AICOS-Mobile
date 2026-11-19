import 'package:flutter/material.dart';

import '../../models/customer_order.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// How the payment sheet ended.
sealed class CustomerPaymentOutcome {
  const CustomerPaymentOutcome();
}

class CustomerPaid extends CustomerPaymentOutcome {
  const CustomerPaid(this.receipt);
  final PaymentReceipt receipt;
}

/// At a table: the customer asked the cashier to come (cash or transfer at the table).
class CustomerCalledStaff extends CustomerPaymentOutcome {
  const CustomerCalledStaff({required this.cash});
  final bool cash;
}

/// Pay an order: pick a method, then a simulated gateway answers success or failure. With the Backend the hosted page
/// (payOS, MoMo, ZaloPay) opens instead and the app checks the transaction when the customer comes back.
class CustomerPaymentSheet extends StatefulWidget {
  const CustomerPaymentSheet({
    required this.order,
    required this.repository,
    required this.branchId,
    this.allowCallStaff = false,
    super.key,
  });

  final CustomerOrder order;
  final CustomerRepository repository;
  final String branchId;

  /// Table orders may be paid to the cashier at the table instead.
  final bool allowCallStaff;

  @override
  State<CustomerPaymentSheet> createState() => _CustomerPaymentSheetState();
}

class _CustomerPaymentSheetState extends State<CustomerPaymentSheet> {
  late final Future<List<CustomerPayMethod>> _methods = widget.repository
      .payMethods(widget.branchId);
  CustomerPayMethod? _method;
  var _atGateway = false;
  var _busy = false;
  String? _error;

  Future<void> _finish(bool succeed) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final receipt = await widget.repository.pay(
        widget.order,
        _method!,
        succeed: succeed,
      );
      if (mounted) Navigator.pop(context, CustomerPaid(receipt));
    } on CustomerException catch (e) {
      setState(() {
        _error = e.message;
        _atGateway = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _atGateway
                  ? 'Cổng thanh toán (giả lập)'
                  : 'Thanh toán đơn ${order.shortCode}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Số tiền ${formatVnd(order.total)}',
              style: const TextStyle(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.onErrorContainer),
                ),
              ),
            if (_atGateway) ..._gateway() else ..._choose(),
          ],
        ),
      ),
    );
  }

  List<Widget> _choose() => [
    FutureBuilder<List<CustomerPayMethod>>(
      future: _methods,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return RadioGroup<CustomerPayMethod>(
          groupValue: _method,
          onChanged: (v) => setState(() => _method = v),
          child: Column(
            children: [
              for (final m in snap.data!)
                RadioListTile<CustomerPayMethod>(
                  value: m,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    m.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  secondary: Icon(switch (m) {
                    CustomerPayMethod.payOs => Icons.qr_code_2,
                    CustomerPayMethod.momo || CustomerPayMethod.zaloPay =>
                      Icons.account_balance_wallet_outlined,
                    CustomerPayMethod.mock => Icons.science_outlined,
                  }),
                ),
            ],
          ),
        );
      },
    ),
    const SizedBox(height: 8),
    FilledButton(
      key: const Key('pay-continue'),
      onPressed: _method == null
          ? null
          : () => setState(() => _atGateway = true),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryContainer,
        minimumSize: const Size.fromHeight(48),
      ),
      child: const Text('Tiếp tục thanh toán'),
    ),
    if (widget.allowCallStaff) ...[
      const SizedBox(height: 12),
      const Text(
        'Hoặc gọi nhân viên ra bàn thu tiền',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.onSurfaceVariant),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () =>
                  Navigator.pop(context, const CustomerCalledStaff(cash: true)),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Tiền mặt'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pop(
                context,
                const CustomerCalledStaff(cash: false),
              ),
              icon: const Icon(Icons.account_balance_outlined),
              label: const Text('Chuyển khoản'),
            ),
          ),
        ],
      ),
    ],
    TextButton(
      onPressed: () => Navigator.pop(context),
      child: const Text('Để sau'),
    ),
  ];

  List<Widget> _gateway() => [
    Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(
            _method == CustomerPayMethod.payOs
                ? Icons.qr_code_2
                : Icons.account_balance_wallet,
            size: 72,
            color: AppColors.primary,
          ),
          const SizedBox(height: 6),
          Text(
            _method!.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Bản demo: không trừ tiền thật. Chọn kết quả giao dịch bên dưới.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    ),
    const SizedBox(height: 14),
    FilledButton(
      key: const Key('pay-success'),
      onPressed: _busy ? null : () => _finish(true),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.tertiary,
        minimumSize: const Size.fromHeight(48),
      ),
      child: Text(_busy ? 'Đang xử lý...' : 'Thanh toán thành công'),
    ),
    const SizedBox(height: 8),
    OutlinedButton(
      onPressed: _busy ? null : () => _finish(false),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
      child: const Text('Giao dịch thất bại'),
    ),
  ];
}
