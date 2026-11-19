import 'package:flutter/material.dart';

import '../../models/customer_loyalty.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_common.dart';

/// "Tích điểm": points and tier at this brand, redeem points for a voucher, vouchers to hunt, my vouchers and the history.
class CustomerLoyaltyScreen extends StatefulWidget {
  const CustomerLoyaltyScreen({
    required this.repository,
    required this.active,
    super.key,
  });

  final CustomerRepository repository;
  final bool active;

  @override
  State<CustomerLoyaltyScreen> createState() => _CustomerLoyaltyScreenState();
}

class _CustomerLoyaltyScreenState extends State<CustomerLoyaltyScreen> {
  late Future<(LoyaltySummary, List<HuntVoucher>, List<CustomerVoucher>)>
  _data = _load();

  Future<(LoyaltySummary, List<HuntVoucher>, List<CustomerVoucher>)>
  _load() async => (
    await widget.repository.loyalty(),
    await widget.repository.hunts(),
    await widget.repository.myVouchers(),
  );

  @override
  void didUpdateWidget(CustomerLoyaltyScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      setState(() {
        _data = _load();
      });
    }
  }

  Future<void> _act(Future<CustomerVoucher> Function() action) async {
    try {
      final v = await action();
      if (mounted) {
        showCustomerMessage(
          context,
          'Đã nhận voucher ${v.code}. Dùng ở bước đặt món.',
        );
      }
    } on CustomerException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    }
    if (mounted) {
      setState(() {
        _data = _load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
      (LoyaltySummary, List<HuntVoucher>, List<CustomerVoucher>)
    >(
      future: _data,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (loyalty, hunts, vouchers) = snap.data!;
        return RefreshIndicator(
          onRefresh: () async => setState(() {
            _data = _load();
          }),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _summary(loyalty),
              const CustomerSectionTitle('Săn voucher'),
              for (final h in hunts) _hunt(h),
              CustomerSectionTitle('Voucher của bạn (${vouchers.length})'),
              if (vouchers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Chưa có voucher.',
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                ),
              for (final v in vouchers) _voucher(v),
              const CustomerSectionTitle('Lịch sử điểm'),
              for (final e in loyalty.history)
                ListTile(
                  dense: true,
                  leading: Icon(
                    e.points >= 0
                        ? Icons.add_circle_outline
                        : Icons.remove_circle_outline,
                    color: e.points >= 0 ? AppColors.tertiary : AppColors.error,
                  ),
                  title: Text(e.note),
                  subtitle: Text(customerDate(e.at)),
                  trailing: Text(
                    '${e.points >= 0 ? '+' : ''}${e.points}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: e.points >= 0
                          ? AppColors.tertiary
                          : AppColors.error,
                    ),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  'Điểm được cộng khi đơn đã thanh toán, dùng chung mọi chi nhánh của quán. Hủy đơn đã trả thì điểm bị trừ lại.',
                  style: TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _summary(LoyaltySummary l) {
    final next = l.nextTier;
    final canRedeem = l.points >= l.minPointsToRedeem;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryContainer, AppColors.primary],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Điểm của bạn',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'Hạng ${l.tier.label}',
                  style: const TextStyle(
                    color: AppColors.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          Text(
            '${l.points}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 40,
              fontWeight: FontWeight.w700,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
          Text(
            next == null
                ? 'Bạn đang ở hạng cao nhất.'
                : 'Còn ${l.pointsToNextTier} điểm để lên hạng ${next.label}',
            style: const TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            '${formatVnd(l.amountPerPoint)} = 1 điểm · đổi từ ${l.minPointsToRedeem} điểm, mỗi điểm giảm ${formatVnd(l.redeemValuePerPoint)}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('loyalty-redeem'),
            onPressed: canRedeem ? () => _act(widget.repository.redeem) : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.secondaryContainer,
              foregroundColor: AppColors.onSecondaryContainer,
            ),
            child: Text(
              canRedeem
                  ? 'Đổi ${l.points} điểm lấy voucher ${formatVnd(l.points * l.redeemValuePerPoint)}'
                  : 'Cần ${l.minPointsToRedeem} điểm để đổi',
            ),
          ),
        ],
      ),
    );
  }

  Widget _hunt(HuntVoucher h) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: h.claimable
            ? AppColors.secondary
            : AppColors.surfaceContainerHighest,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(h.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(
          'Mua ${h.requiredOrders} đơn từ ${formatVnd(h.minPerOrder)}',
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (h.ordersDone / h.requiredOrders).clamp(0, 1).toDouble(),
          minHeight: 6,
          borderRadius: BorderRadius.circular(9),
          backgroundColor: AppColors.surfaceContainerHighest,
          color: AppColors.secondary,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              '${h.ordersDone > h.requiredOrders ? h.requiredOrders : h.ordersDone}/${h.requiredOrders} đơn',
              style: const TextStyle(fontSize: 12),
            ),
            const Spacer(),
            if (h.claimed)
              const Text(
                'Đã nhận',
                style: TextStyle(
                  color: AppColors.tertiary,
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              FilledButton(
                onPressed: h.claimable
                    ? () => _act(() => widget.repository.claimHunt(h))
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Nhận voucher'),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _voucher(CustomerVoucher v) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.primaryFixed,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        const Icon(Icons.local_offer, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                v.percent ? 'Giảm ${v.value}%' : 'Giảm ${formatVnd(v.value)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              Text(
                '${v.minOrder > 0 ? 'Đơn từ ${formatVnd(v.minOrder)} · ' : ''}HSD ${v.expiresAt.day}/${v.expiresAt.month}/${v.expiresAt.year}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        SelectableText(
          v.code,
          style: const TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
