import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_state_views.dart';
import 'member_vouchers_view.dart';

/// Vouchers of the signed-in customer. Applying one is the cashier's decision: the app shows the code, it never
/// computes or applies a discount itself. A guest sees none.
class CustomerVouchersScreen extends StatefulWidget {
  const CustomerVouchersScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<CustomerVouchersScreen> createState() => _CustomerVouchersScreenState();
}

class _CustomerVouchersScreenState extends State<CustomerVouchersScreen> {
  CustomerHub get hub => widget.hub;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => hub.account.load(silent: true));
  }

  @override
  Widget build(BuildContext context) => hub.vouchers != null
      ? MemberVouchersView(hub: hub)
      : _demo(context);

  Widget _demo(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([hub.account, hub.context]),
    builder: (context, _) {
      final account = hub.account;
      return Scaffold(
        appBar: AppBar(title: const Text('Ưu đãi của tôi')),
        body: SafeArea(
          child: !hub.context.isCustomer
              ? const CustomerEmptyView(
                  icon: Icons.lock_outline,
                  title: 'Cần đăng nhập',
                  message: 'Đăng nhập để xem ưu đãi cá nhân.',
                )
              : account.status == LoadStatus.error
              ? CustomerErrorView(
                  message: account.error ?? 'Không tải được ưu đãi.',
                  onRetry: account.load,
                )
              : account.status != LoadStatus.ready
              ? const CustomerLoadingView()
              : account.vouchers.isEmpty
              ? const CustomerEmptyView(
                  icon: Icons.card_giftcard,
                  title: 'Chưa có ưu đãi',
                  message: 'Ưu đãi dành cho bạn sẽ xuất hiện ở đây.',
                )
              : CustomerContentBox(
                  maxWidth: 640,
                  child: RefreshIndicator(
                    onRefresh: () => account.load(silent: true),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          hub.isDemo
                              ? 'Dữ liệu ưu đãi trong bản Demo là fixture. Việc áp dụng do thu ngân quyết định.'
                              : 'Đưa mã cho thu ngân khi thanh toán. Việc áp dụng do thu ngân quyết định.',
                          style: TextStyle(
                            color: AppColors.outline,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final voucher in account.vouchers)
                          _VoucherCard(voucher: voucher),
                      ],
                    ),
                  ),
                ),
        ),
      );
    },
  );
}

class _VoucherCard extends StatelessWidget {
  const _VoucherCard({required this.voucher});
  final CustomerVoucher voucher;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: voucher.birthday
          ? AppColors.secondaryFixed
          : AppColors.tertiaryFixed.withValues(alpha: .6),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('voucher-${voucher.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(voucher.title),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(voucher.description),
                const SizedBox(height: 10),
                SelectableText(
                  voucher.code,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Đưa mã này cho thu ngân khi thanh toán. Ứng dụng không tự áp dụng giảm giá.',
                  style: TextStyle(fontSize: 12, height: 1.4),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: voucher.code));
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                },
                child: const Text('Sao chép mã'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Đóng'),
              ),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                voucher.birthday ? Icons.cake_outlined : Icons.card_giftcard,
                color: AppColors.primary,
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      voucher.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      voucher.description,
                      style: const TextStyle(fontSize: 12, height: 1.35),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hạn dùng: ${voucher.expiresAt.day.toString().padLeft(2, '0')}/${voucher.expiresAt.month.toString().padLeft(2, '0')}/${voucher.expiresAt.year}',
                      style: const TextStyle(
                        color: AppColors.outline,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
