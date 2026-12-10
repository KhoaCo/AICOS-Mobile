import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../models/order_creation_models.dart';
import '../../services/customer/phone_otp_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_demo_panel.dart';
import '../../widgets/customer/customer_info_sheets.dart';
import '../../widgets/customer/customer_login_sheet.dart';
import '../../widgets/customer/customer_product_card.dart';
import '../../widgets/customer/customer_product_flow.dart';
import '../../widgets/customer/customer_profile_edit_sheet.dart';
import '../../widgets/customer/customer_register_sheet.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/customer_tab_header.dart';
import 'customer_feedback_screen.dart';
import 'customer_history_screen.dart';
import 'customer_preferences_screen.dart';
import 'customer_vouchers_screen.dart';

/// Account tab. Guests see sign-in and help; signed-in customers see profile, vouchers, history and Demo suggestions.
class CustomerProfileTab extends StatelessWidget {
  const CustomerProfileTab({super.key});

  Future<void> _logout(BuildContext context, CustomerHub hub) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: Text(
          'Ưu đãi, lịch sử và hồ sơ của bạn sẽ được ẩn khỏi thiết bị này.'
          '${hub.context.session == null ? '' : ' Bạn sẽ rời bàn ${hub.context.session!.tableCode}: đơn của bàn vẫn ở quán, đăng nhập lại để xem tiếp. Sau khi đăng xuất bạn có thể quét QR bàn khác như khách vãng lai.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ở lại'),
          ),
          FilledButton(
            key: const ValueKey('logout-yes'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (ok == true) hub.context.logout();
  }

  @override
  Widget build(BuildContext context) {
    final scope = CustomerScope.of(context);
    final hub = scope.hub;
    return ListenableBuilder(
      listenable: Listenable.merge([hub.context, hub.account]),
      builder: (context, _) {
        final identity = hub.context.identity;
        return CustomerContentBox(
          maxWidth: 760,
          child: ListView(
            key: const PageStorageKey('customer-profile'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              CustomerTabHeader(title: 'Cá nhân', showDemo: hub.isDemo),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (identity == null)
                      _GuestCard(
                        ordering: hub.repository.capabilities.scan,
                        onLogin: () => hub.repository.capabilities.login
                            ? showCustomerLogin(context, hub)
                            : showFeatureUnavailable(
                                context,
                                'Đăng nhập khách hàng',
                              ),
                        // A phone number gets its account at the first sign-in; the email sign-up sheet only comes back with AICOS_EMAIL_LOGIN.
                        onRegister:
                            hub.context.multiBrand &&
                                (PhoneAuthConfig.emailLogin ||
                                    !phoneLoginReady(hub))
                            ? () => showCustomerRegister(context, hub)
                            : null,
                      )
                    else ...[
                      if (!identity.detailsKnown)
                        _DetailsRetry(controller: hub.context),
                      _ProfileCard(
                        identity: identity,
                        onEdit: () =>
                            showProfileEditSheet(context, hub.context),
                      ),
                      const SizedBox(height: 10),
                      _Row(
                        key: const ValueKey('profile-vouchers'),
                        icon: Icons.card_giftcard,
                        title: hub.vouchers == null
                            ? 'Voucher của tôi'
                            : 'Ưu đãi của tôi',
                        subtitle: hub.account.status == LoadStatus.ready
                            ? '${hub.account.vouchers.length} ưu đãi'
                            : 'Đang tải…',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CustomerVouchersScreen(hub: hub),
                          ),
                        ),
                      ),
                      _Row(
                        key: const ValueKey('profile-history'),
                        icon: Icons.history,
                        title: 'Lịch sử mua hàng',
                        subtitle: hub.account.status == LoadStatus.ready
                            ? '${hub.account.history.length} đơn gần đây'
                            : 'Đang tải…',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CustomerHistoryScreen(hub: hub),
                          ),
                        ),
                      ),
                      if (hub.engage != null) ...[
                        _Row(
                          key: const ValueKey('profile-feedback'),
                          icon: Icons.star_outline,
                          title: 'Đánh giá đơn hàng',
                          subtitle: 'Chấm sao các đơn đã nhận',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CustomerFeedbackScreen(hub: hub),
                            ),
                          ),
                        ),
                        _Row(
                          key: const ValueKey('profile-preferences'),
                          icon: Icons.tune,
                          title: 'Khẩu vị',
                          subtitle: 'Mức đường, mức đá, ghi chú',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  CustomerPreferencesScreen(hub: hub),
                            ),
                          ),
                        ),
                      ],
                      if (hub.account.vouchers.any((v) => v.birthday))
                        const _BirthdayCard(),
                      _Suggestions(hub: hub),
                    ],
                    const SizedBox(height: 8),
                    _Row(
                      icon: Icons.support_agent,
                      title: 'Hỗ trợ khách hàng',
                      subtitle: 'Hotline và thông tin liên hệ',
                      onTap: () =>
                          showSupportSheet(context, hub.context.branch),
                    ),
                    _Row(
                      icon: Icons.storefront_outlined,
                      title: 'Thông tin chi nhánh',
                      subtitle: hub.context.branch?.name ?? '',
                      onTap: () => showBranchInfoSheet(
                        context,
                        hub.context.branch!,
                        hub.context.session,
                      ),
                    ),
                    if (hub.demo != null)
                      _Row(
                        key: const ValueKey('profile-demo-panel'),
                        icon: Icons.science_outlined,
                        title: 'Bảng điều khiển Demo',
                        subtitle: 'Giả lập Bar, thu ngân, lỗi mạng',
                        onTap: () => showDemoPanel(context, hub),
                      ),
                    if (identity != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('logout'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: AppColors.error,
                        ),
                        onPressed: () => _logout(context, hub),
                        icon: const Icon(Icons.logout),
                        label: const Text('Đăng xuất'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GuestCard extends StatelessWidget {
  const _GuestCard({
    required this.onLogin,
    required this.ordering,
    this.onRegister,
  });
  final VoidCallback onLogin;

  /// Null when sign-up is not available (Demo Mode has a fixed demo account).
  final VoidCallback? onRegister;

  /// False on the real Backend R1: only browsing is available, so the copy must not promise ordering or sign-in.
  final bool ordering;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: CircleAvatar(
            radius: 38,
            backgroundColor: AppColors.secondaryFixed,
            child: Text('☕', style: TextStyle(fontSize: 38)),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Khách vãng lai',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.primary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Text(
          'Trải nghiệm AICOS',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 10),
        Text(
          ordering
              ? 'Khách vẫn xem menu, quét QR và gọi món bình thường. Đăng nhập để xem ưu đãi cá nhân, '
                    'lịch sử mua hàng và quà sinh nhật. Tài khoản tách riêng với khách: sau khi đăng nhập, bạn quét lại QR trên bàn để gọi món.'
              : 'Hiện bạn xem được thực đơn và thông tin chi nhánh. Đặt món bằng QR và đăng nhập khách hàng chưa khả dụng ở bản này.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const ValueKey('profile-login'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: onLogin,
          icon: const Icon(Icons.login),
          label: const Text('Đăng nhập'),
        ),
        if (onRegister != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const ValueKey('profile-register'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: onRegister,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Đăng ký tài khoản'),
          ),
        ],
      ],
    ),
  );
}

/// Reads tier and points again, a few times with growing waits, while they are unknown; stops when they arrive or the screen goes away.
class _DetailsRetry extends StatefulWidget {
  const _DetailsRetry({required this.controller});
  final CustomerContextController controller;

  @override
  State<_DetailsRetry> createState() => _DetailsRetryState();
}

class _DetailsRetryState extends State<_DetailsRetry> {
  static const _waits = [1, 2, 4, 8, 15];
  Timer? _timer;
  var _attempt = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    if (_attempt >= _waits.length) return;
    _timer = Timer(Duration(seconds: _waits[_attempt++]), () async {
      await widget.controller.refreshIdentity();
      if (mounted && widget.controller.identity?.detailsKnown == false) {
        _schedule();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.identity, required this.onEdit});
  final CustomerIdentity identity;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final birthday = identity.birthday;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primaryContainer,
                child: Text(
                  identity.initial,
                  style: const TextStyle(
                    color: AppColors.onPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      identity.displayName,
                      key: const ValueKey('profile-display-name'),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      key: const ValueKey('profile-tier'),
                      identity.detailsKnown
                          ? '${identity.tier} · ${identity.points} điểm'
                          : 'Chưa cập nhật hạng và điểm',
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const ValueKey('profile-edit'),
                tooltip: 'Sửa hồ sơ',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${identity.email}\n${identity.phone}'
            '${birthday == null ? '' : '\nSinh nhật: ${birthday.day.toString().padLeft(2, '0')}/${birthday.month.toString().padLeft(2, '0')}'}',
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _BirthdayCard extends StatelessWidget {
  const _BirthdayCard();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('birthday-card'),
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.secondaryFixed,
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      children: [
        Icon(Icons.cake_outlined, color: AppColors.secondary),
        SizedBox(width: 10),
        Expanded(
          child: Text(
            'Bạn có quà sinh nhật trong mục Ưu đãi. Thu ngân sẽ quyết định việc áp dụng.',
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.hub});
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) {
    final products = <Product>[
      for (final id in hub.account.suggestedProductIds)
        ?hub.catalog.productById(id),
    ];
    if (products.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        const Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Gợi ý cho bạn',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            DemoBadge(label: 'DEMO · FIXTURE'),
          ],
        ),
        const SizedBox(height: 2),
        const Text(
          'Danh sách cố định dựa trên lịch sử Demo, không phải gợi ý của AI thật.',
          key: ValueKey('suggestions-note'),
          style: TextStyle(color: AppColors.outline, fontSize: 12),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final product in products)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: SizedBox(
                      width: 172,
                      child: CustomerProductCard(
                        product: product,
                        onOpen: () => openProductSheet(context, hub, product),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 8),
    color: Colors.white,
    child: ListTile(
      onTap: onTap,
      minVerticalPadding: 10,
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
    ),
  );
}
