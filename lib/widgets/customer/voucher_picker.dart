import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../models/customer/voucher_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'customer_login_sheet.dart';
import 'customer_state_views.dart';

/// The choice made in the picker: a previewed voucher, or [removed] to go without one.
class VoucherChoice {
  const VoucherChoice(this.quote) : removed = false;
  const VoucherChoice.none() : quote = null, removed = true;
  final VoucherQuote? quote;
  final bool removed;
}

/// Lets the member pick one of the vouchers they already own (claimed from the hunt or given by the shop) for an order of [amount] at
/// [branchId]. The server previews the discount (`POST /customers/vouchers/validate`); a voucher that does not fit is refused with the
/// server's reason. Returns null when the sheet is closed without a choice.
Future<VoucherChoice?> showVoucherPicker(
  BuildContext context,
  CustomerHub hub, {
  required int amount,
  required String? branchId,
  required String current,
}) => showCustomerSheet<VoucherChoice>(
  context,
  builder: (_) => _VoucherPickerSheet(
    hub: hub,
    amount: amount,
    branchId: branchId,
    current: current,
  ),
);

class _VoucherPickerSheet extends StatefulWidget {
  const _VoucherPickerSheet({
    required this.hub,
    required this.amount,
    required this.branchId,
    required this.current,
  });
  final CustomerHub hub;
  final int amount;
  final String? branchId;
  final String current;

  @override
  State<_VoucherPickerSheet> createState() => _VoucherPickerSheetState();
}

class _VoucherPickerSheetState extends State<_VoucherPickerSheet> {
  List<MemberVoucher>? _mine;
  String? _loadError;
  String? _checking;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _mine = null;
      _loadError = null;
    });
    try {
      final list = await widget.hub.vouchers!.mine();
      if (mounted) setState(() => _mine = list);
    } on CustomerApiException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  Future<void> _pick(MemberVoucher voucher) async {
    if (_checking != null) return;
    setState(() {
      _checking = voucher.code;
      _error = null;
    });
    try {
      final quote = await widget.hub.vouchers!.preview(
        code: voucher.code,
        orderAmount: widget.amount,
        branchId: widget.branchId,
      );
      if (!mounted) return;
      if (quote.discount <= 0) {
        setState(() {
          _checking = null;
          _error = 'Mã ${voucher.code} không giảm được cho đơn này.';
        });
        return;
      }
      Navigator.pop(context, VoucherChoice(quote));
    } on CustomerApiException catch (e) {
      if (mounted) {
        setState(() {
          _checking = null;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = _mine;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Chọn voucher',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Đơn tạm tính ${formatVnd(widget.amount)}. Chỉ dùng được voucher bạn đã lấy; săn thêm ở mục Ưu đãi của tôi.',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            if (_error != null)
              Container(
                key: const ValueKey('voucher-pick-error'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.onErrorContainer,
                    fontSize: 13,
                  ),
                ),
              ),
            Flexible(
              child: _loadError != null
                  ? CustomerErrorView(message: _loadError!, onRetry: _load)
                  : mine == null
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : mine.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Bạn chưa có voucher nào. Vào Cá nhân → Ưu đãi của tôi → Săn voucher để lấy.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.outline, height: 1.4),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      children: [
                        for (final v in mine)
                          Card(
                            elevation: 0,
                            color: v.code == widget.current
                                ? AppColors.primaryFixed
                                : AppColors.surfaceContainerLow,
                            child: ListTile(
                              key: ValueKey('voucher-pick-${v.code}'),
                              enabled: _checking == null,
                              onTap: () => _pick(v),
                              leading: const Icon(
                                Icons.local_offer_outlined,
                                color: AppColors.primary,
                              ),
                              title: Text(
                                '${v.label} · ${v.code}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  v.minOrderText,
                                  if (v.expiresAt != null)
                                    'HSD ${_day(v.expiresAt!)}',
                                ].join(' · '),
                              ),
                              trailing: _checking == v.code
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : v.code == widget.current
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: AppColors.primary,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
            ),
            if (widget.current.isNotEmpty)
              TextButton.icon(
                key: const ValueKey('voucher-remove'),
                onPressed: () =>
                    Navigator.pop(context, const VoucherChoice.none()),
                icon: const Icon(Icons.close),
                label: const Text('Bỏ voucher'),
              ),
          ],
        ),
      ),
    );
  }
}

/// The voucher line of a cart: "Chọn voucher" for a member, a sign-in hint for a guest, and the discount once one is picked.
class VoucherCartRow extends StatelessWidget {
  const VoucherCartRow({
    required this.hub,
    required this.amount,
    required this.branchId,
    required this.code,
    required this.discount,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });
  final CustomerHub hub;
  final int amount;
  final String? branchId;
  final String code;
  final int discount;
  final bool enabled;
  final void Function(String code, int discount) onChanged;

  Future<void> _open(BuildContext context) async {
    if (!hub.context.isCustomer) {
      await showCustomerLogin(context, hub);
      return;
    }
    final choice = await showVoucherPicker(
      context,
      hub,
      amount: amount,
      branchId: branchId,
      current: code,
    );
    if (choice == null) return;
    if (choice.removed) {
      onChanged('', 0);
    } else {
      onChanged(choice.quote!.code, choice.quote!.discount);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (hub.vouchers == null) return const SizedBox.shrink();
    final member = hub.context.isCustomer;
    return Card(
      key: const ValueKey('cart-voucher'),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      color: code.isEmpty
          ? AppColors.surfaceContainerLow
          : AppColors.tertiaryFixed.withValues(alpha: .6),
      child: ListTile(
        enabled: enabled,
        onTap: () => _open(context),
        leading: const Icon(Icons.local_offer_outlined, color: AppColors.primary),
        title: Text(
          code.isEmpty ? 'Voucher' : 'Mã $code',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          !member
              ? 'Đăng nhập để dùng voucher đã lấy'
              : code.isEmpty
              ? 'Chọn voucher của bạn để giảm giá'
              : 'Giảm ${formatVnd(discount)} (tạm tính, quán kiểm tra lại khi đặt)',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

String _day(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
