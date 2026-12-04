import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../models/customer/voucher_models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_state_views.dart';

/// "Ưu đãi của tôi" against the real Backend, laid out like the website's loyalty page: the vouchers the member owns (usable at checkout)
/// and the vouchers to hunt. A hunted voucher becomes the member's own only after "Lấy voucher"; only owned vouchers can be applied.
class MemberVouchersView extends StatefulWidget {
  const MemberVouchersView({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<MemberVouchersView> createState() => _MemberVouchersViewState();
}

class _MemberVouchersViewState extends State<MemberVouchersView> {
  List<MemberVoucher>? _mine;
  List<HuntVoucher>? _hunts;
  String? _mineError, _huntError;
  String? _claiming;

  @override
  void initState() {
    super.initState();
    if (widget.hub.context.isCustomer) _load();
  }

  Future<void> _load() async {
    final repo = widget.hub.vouchers!;
    setState(() {
      _mineError = _huntError = null;
    });
    await Future.wait([
      repo
          .mine()
          .then((v) => _mine = v)
          .catchError((Object e) {
            _mineError = e is CustomerApiException
                ? e.message
                : 'Không tải được voucher.';
            return const <MemberVoucher>[];
          }),
      repo
          .hunts()
          .then((v) => _hunts = v)
          .catchError((Object e) {
            _huntError = e is CustomerApiException
                ? e.message
                : 'Không tải được voucher săn.';
            return const <HuntVoucher>[];
          }),
    ]);
    if (mounted) setState(() {});
  }

  Future<void> _claim(HuntVoucher hunt) async {
    if (_claiming != null) return;
    setState(() => _claiming = hunt.id);
    try {
      final code = await widget.hub.vouchers!.claim(hunt.id);
      if (!mounted) return;
      showCustomerMessage(
        context,
        'Đã lấy voucher $code. Xem trong "Voucher của tôi".',
      );
      await _load();
      // The profile row counts the member's vouchers.
      await widget.hub.account.load(silent: true);
    } on CustomerApiException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _claiming = null);
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Ưu đãi của tôi'),
        bottom: widget.hub.context.isCustomer
            ? const TabBar(
                tabs: [
                  Tab(key: ValueKey('vouchers-tab-mine'), text: 'Voucher của tôi'),
                  Tab(key: ValueKey('vouchers-tab-hunt'), text: 'Săn voucher'),
                ],
              )
            : null,
      ),
      body: SafeArea(
        child: !widget.hub.context.isCustomer
            ? const CustomerEmptyView(
                icon: Icons.lock_outline,
                title: 'Cần đăng nhập',
                message: 'Đăng nhập để xem và săn voucher.',
              )
            : TabBarView(children: [_mineTab(), _huntTab()]),
      ),
    ),
  );

  Widget _mineTab() {
    final mine = _mine;
    if (_mineError != null && mine == null) {
      return CustomerErrorView(message: _mineError!, onRetry: _load);
    }
    if (mine == null) return const CustomerLoadingView();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Chọn voucher ở bước đặt món hoặc đặt trước để trừ thẳng vào tiền. Mỗi mã dùng một lần.',
            style: TextStyle(color: AppColors.outline, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (mine.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: CustomerEmptyView(
                icon: Icons.card_giftcard,
                title: 'Chưa có voucher',
                message: 'Qua tab "Săn voucher" để lấy voucher của quán.',
              ),
            ),
          for (final v in mine) _MineCard(voucher: v),
        ],
      ),
    );
  }

  Widget _huntTab() {
    final hunts = _hunts;
    if (_huntError != null && hunts == null) {
      return CustomerErrorView(message: _huntError!, onRetry: _load);
    }
    if (hunts == null) return const CustomerLoadingView();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Hoàn tất đủ số đơn yêu cầu rồi bấm "Lấy voucher". Voucher chỉ dùng được sau khi bạn đã lấy.',
            style: TextStyle(color: AppColors.outline, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (hunts.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: CustomerEmptyView(
                icon: Icons.search,
                title: 'Chưa có voucher để săn',
                message: 'Quán chưa mở đợt săn voucher nào.',
              ),
            ),
          for (final h in hunts)
            _HuntCard(
              hunt: h,
              busy: _claiming == h.id,
              onClaim: _claiming == null && h.canClaim && !h.claimed
                  ? () => _claim(h)
                  : null,
            ),
        ],
      ),
    );
  }
}

String _day(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

class _MineCard extends StatelessWidget {
  const _MineCard({required this.voucher});
  final MemberVoucher voucher;

  @override
  Widget build(BuildContext context) => Card(
    key: ValueKey('my-voucher-${voucher.code}'),
    elevation: 0,
    color: AppColors.tertiaryFixed.withValues(alpha: .6),
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      minVerticalPadding: 12,
      leading: const Icon(
        Icons.card_giftcard,
        color: AppColors.primary,
        size: 30,
      ),
      title: Text(
        voucher.label,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        [
          'Mã ${voucher.code}',
          voucher.minOrderText,
          if (voucher.expiresAt != null) 'HSD ${_day(voucher.expiresAt!)}',
        ].join(' · '),
      ),
      trailing: IconButton(
        tooltip: 'Sao chép mã',
        icon: const Icon(Icons.copy),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: voucher.code));
          if (context.mounted) {
            showCustomerMessage(context, 'Đã sao chép mã ${voucher.code}.');
          }
        },
      ),
    ),
  );
}

class _HuntCard extends StatelessWidget {
  const _HuntCard({
    required this.hunt,
    required this.busy,
    required this.onClaim,
  });
  final HuntVoucher hunt;
  final bool busy;
  final VoidCallback? onClaim;

  @override
  Widget build(BuildContext context) {
    final progress = hunt.requiredOrders <= 0
        ? 1.0
        : (hunt.counted / hunt.requiredOrders).clamp(0.0, 1.0);
    return Card(
      key: ValueKey('hunt-${hunt.id}'),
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
                const Icon(Icons.local_offer_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hunt.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (hunt.expiresAt != null)
                  Text(
                    'HSD ${_day(hunt.expiresAt!)}',
                    style: const TextStyle(
                      color: AppColors.outline,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
            if (hunt.ruleText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                hunt.ruleText,
                style: const TextStyle(fontSize: 12, height: 1.35),
              ),
            ],
            if (hunt.requiredOrders > 0) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 4),
              Text(
                'Tiến độ: ${hunt.progressText}',
                style: const TextStyle(color: AppColors.outline, fontSize: 11),
              ),
            ],
            const SizedBox(height: 10),
            if (hunt.claimed)
              Text(
                'Đã lấy${hunt.claimedCode == null ? '' : ' · mã ${hunt.claimedCode}'}',
                key: ValueKey('hunt-claimed-${hunt.id}'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              FilledButton(
                key: ValueKey('hunt-claim-${hunt.id}'),
                onPressed: onClaim,
                child: Text(
                  busy
                      ? 'Đang lấy…'
                      : hunt.canClaim
                      ? 'Lấy voucher'
                      : 'Chưa đủ điều kiện',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
