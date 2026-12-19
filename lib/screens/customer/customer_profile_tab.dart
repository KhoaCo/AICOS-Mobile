import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../models/order_creation_models.dart';
import '../../services/customer/phone_otp_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/ai_chat_fab.dart';
import '../../widgets/customer/customer_demo_panel.dart';
import '../../widgets/customer/customer_info_sheets.dart';
import '../../widgets/customer/customer_login_sheet.dart';
import '../../widgets/customer/customer_product_card.dart';
import '../../widgets/customer/customer_product_flow.dart';
import '../../widgets/customer/customer_profile_edit_sheet.dart';
import '../../widgets/customer/customer_register_sheet.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import 'customer_feedback_screen.dart';
import 'customer_history_screen.dart';
import 'customer_preferences_screen.dart';
import 'customer_vouchers_screen.dart';

/// How far the card under the header rides up over it.
const _cardOverlap = 44.0;

/// Account tab. A dark header with the avatar, the name and the tier, a card that rides over it (sign-in for a guest; vouchers, recent
/// orders and points for a signed-in customer), then grouped rows. Guests see sign-in and shortcuts; signed-in customers also see
/// their details, vouchers, history and Demo suggestions.
class CustomerProfileTab extends StatelessWidget {
  const CustomerProfileTab({super.key});

  static void _open(BuildContext context, Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  static Widget _scanTile(CustomerScope scope, {required bool signedIn}) =>
      _Tile(
        icon: Icons.qr_code_scanner,
        title: 'Quét QR gọi món tại bàn',
        subtitle: signedIn
            ? 'Đặt món trực tiếp tại bàn'
            : 'Đặt món trực tiếp không cần đăng nhập',
        onTap: () => scope.goToTab(CustomerTab.scan),
      );

  static Widget _ordersTile(CustomerScope scope) => _Tile(
    icon: Icons.receipt_long_outlined,
    title: 'Đơn hàng trên thiết bị này',
    subtitle: 'Theo dõi đơn vừa đặt gần đây',
    onTap: () => scope.goToTab(CustomerTab.orders),
  );

  static Widget _branchTile(BuildContext context, CustomerHub hub) => _Tile(
    icon: Icons.storefront_outlined,
    title: 'Thông tin chi nhánh',
    subtitle: hub.context.branch?.name ?? '',
    onTap: () {
      final branch = hub.context.branch;
      if (branch != null) {
        showBranchInfoSheet(context, branch, hub.context.session);
      }
    },
  );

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
        final caps = hub.repository.capabilities;
        final branch = hub.context.branch;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          // The header is dark and reaches the top of the screen: the status bar icons turn light.
          value: SystemUiOverlayStyle.light,
          child: CustomerContentBox(
            maxWidth: 760,
            // The whole page is built at once (it is short), so the header is still there after the page was scrolled.
            child: SingleChildScrollView(
              key: const PageStorageKey('customer-profile'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AccountHeader(
                    showDemo: hub.isDemo,
                    guest: identity == null,
                    name: identity?.displayName ?? 'Khách chưa đăng nhập',
                    initial: identity?.initial,
                    subtitle: identity == null
                        ? (caps.scan
                              ? 'Bạn vẫn có thể xem menu & quét QR gọi món'
                              : 'Bạn vẫn có thể xem menu và thông tin chi nhánh')
                        : identity.phone.isNotEmpty
                        ? _maskedPhone(identity.phone)
                        : identity.email,
                    badge: identity == null
                        ? null
                        : identity.detailsKnown
                        ? identity.tier
                        : 'Chưa cập nhật hạng và điểm',
                  ),
                  // The card and everything after it ride up over the header; the empty strip this leaves at the end is the page's bottom space.
                  Transform.translate(
                    offset: const Offset(0, -_cardOverlap),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        _cardOverlap,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (identity == null)
                            _GuestCard(
                              ordering: caps.scan,
                              onLogin: () => caps.login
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
                            _StatsCard(
                              vouchers: hub.account.status == LoadStatus.ready
                                  ? '${hub.account.vouchers.length}'
                                  : '–',
                              // The server gives the last 30 orders: a full page is shown as «30+», never as the total.
                              orders: hub.account.status == LoadStatus.ready
                                  ? (hub.account.history.length >= 30
                                        ? '30+'
                                        : '${hub.account.history.length}')
                                  : '–',
                              points: identity.detailsKnown
                                  ? '${identity.points}'
                                  : '–',
                              onVouchers: () => _open(
                                context,
                                CustomerVouchersScreen(hub: hub),
                              ),
                              onOrders: () => _open(
                                context,
                                CustomerHistoryScreen(hub: hub),
                              ),
                            ),
                            if (hub.account.vouchers.any((v) => v.birthday))
                              const _BirthdayCard(),
                          ],
                          const SizedBox(height: 14),
                          if (identity == null)
                            _Section(
                              title: 'Tiện ích nhanh',
                              children: [
                                if (caps.scan)
                                  _scanTile(scope, signedIn: false),
                                _ordersTile(scope),
                                if (branch != null) _branchTile(context, hub),
                              ],
                            )
                          else ...[
                            _Section(
                              title: 'Tài khoản & Tiện ích',
                              children: [
                                _Tile(
                                  key: const ValueKey('profile-edit'),
                                  icon: Icons.person_outline,
                                  title: 'Thông tin cá nhân',
                                  subtitle: identity.email.isNotEmpty
                                      ? identity.email
                                      : 'Tên, số điện thoại, sinh nhật',
                                  onTap: () => showProfileEditSheet(
                                    context,
                                    hub.context,
                                  ),
                                ),
                                _Tile(
                                  key: const ValueKey('profile-vouchers'),
                                  icon: Icons.card_giftcard,
                                  title: hub.vouchers == null
                                      ? 'Voucher của tôi'
                                      : 'Ưu đãi của tôi',
                                  subtitle:
                                      hub.account.status == LoadStatus.ready
                                      ? '${hub.account.vouchers.length} ưu đãi'
                                      : 'Đang tải…',
                                  onTap: () => _open(
                                    context,
                                    CustomerVouchersScreen(hub: hub),
                                  ),
                                ),
                                _Tile(
                                  key: const ValueKey('profile-history'),
                                  icon: Icons.history,
                                  title: 'Lịch sử mua hàng',
                                  subtitle:
                                      hub.account.status == LoadStatus.ready
                                      ? '${hub.account.history.length} đơn gần đây'
                                      : 'Đang tải…',
                                  onTap: () => _open(
                                    context,
                                    CustomerHistoryScreen(hub: hub),
                                  ),
                                ),
                                if (hub.engage != null) ...[
                                  _Tile(
                                    key: const ValueKey('profile-feedback'),
                                    icon: Icons.star_outline,
                                    title: 'Đánh giá đơn hàng',
                                    subtitle: 'Chấm sao các đơn đã nhận',
                                    onTap: () => _open(
                                      context,
                                      CustomerFeedbackScreen(hub: hub),
                                    ),
                                  ),
                                  _Tile(
                                    key: const ValueKey('profile-preferences'),
                                    icon: Icons.tune,
                                    title: 'Khẩu vị',
                                    subtitle: 'Mức đường, mức đá, ghi chú',
                                    onTap: () => _open(
                                      context,
                                      CustomerPreferencesScreen(hub: hub),
                                    ),
                                  ),
                                ],
                                if (caps.scan) _scanTile(scope, signedIn: true),
                              ],
                            ),
                            _Suggestions(hub: hub),
                          ],
                          const SizedBox(height: 14),
                          _Section(
                            title: 'Hỗ trợ & Cài đặt',
                            children: [
                              _Tile(
                                key: const ValueKey('profile-ai'),
                                icon: Icons.auto_awesome,
                                title: 'Trợ lý AICOS AI',
                                subtitle: 'Hỏi món, gợi ý đồ uống theo khẩu vị',
                                onTap: () => openAiChatSheet(context, hub),
                              ),
                              _Tile(
                                key: const ValueKey('profile-support'),
                                icon: Icons.support_agent,
                                title: 'Hỗ trợ khách hàng',
                                subtitle: 'Hotline và thông tin liên hệ',
                                onTap: () => showSupportSheet(context, branch),
                              ),
                              if (identity != null && branch != null)
                                _branchTile(context, hub),
                              if (hub.demo != null)
                                _Tile(
                                  key: const ValueKey('profile-demo-panel'),
                                  icon: Icons.science_outlined,
                                  title: 'Bảng điều khiển Demo',
                                  subtitle: 'Giả lập Bar, thu ngân, lỗi mạng',
                                  onTap: () => showDemoPanel(context, hub),
                                ),
                              if (identity != null)
                                _Tile(
                                  key: const ValueKey('logout'),
                                  icon: Icons.logout,
                                  title: 'Đăng xuất',
                                  subtitle: '',
                                  danger: true,
                                  onTap: () => _logout(context, hub),
                                ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'AICOS Smart Coffee',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.outline,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dark rounded header: the title, the avatar, the name and a line under it. It pads itself below the status bar (the shell leaves
/// that strip to this page).
class _AccountHeader extends StatelessWidget {
  const _AccountHeader({
    required this.guest,
    required this.name,
    required this.subtitle,
    required this.showDemo,
    this.initial,
    this.badge,
  });

  final bool guest, showDemo;
  final String name, subtitle;
  final String? initial;

  /// The member tier (or the note that it is not known yet); null for a guest.
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(20, top + 12, 12, _cardOverlap + 20),
      decoration: const BoxDecoration(
        // The same brown gradient as the AI chat header and button.
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    const Text(
                      'Tài khoản',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (showDemo) const DemoBadge(),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: AppColors.primaryFixed,
                  child: guest
                      ? const Icon(
                          Icons.person,
                          size: 44,
                          color: AppColors.primaryContainer,
                        )
                      : Text(
                          initial ?? '?',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        key: guest
                            ? null
                            : const ValueKey('profile-display-name'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: AppColors.primaryFixed,
                            fontSize: 14,
                            height: 1.3,
                          ),
                        ),
                      ],
                      if (badge != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badge!,
                            key: const ValueKey('profile-tier'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// White card with a soft shadow, used for the sign-in card and the row groups.
BoxDecoration _cardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: AppColors.outlineVariant),
  boxShadow: const [
    BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 4)),
  ],
);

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
    decoration: _cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.card_giftcard,
              size: 38,
              color: AppColors.secondary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ordering
                        ? 'Đăng nhập để mở khóa quyền lợi'
                        : 'Xem thực đơn và chi nhánh',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ordering
                        ? 'Lưu đơn hàng, tích điểm mỗi ly và nhận mã giảm giá'
                        : 'Đặt món bằng QR và đăng nhập khách hàng chưa khả dụng ở bản này.',
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                key: const ValueKey('profile-login'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryContainer,
                  foregroundColor: AppColors.onPrimary,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onLogin,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Đăng nhập',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
              ),
            ),
            if (onRegister != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('profile-register'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(
                      color: AppColors.primaryContainer,
                      width: 1.4,
                    ),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: onRegister,
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Đăng ký',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
  );
}

/// Email, phone and birthday of the signed-in customer.
/// «098 •••• 5678»: the number without its middle, for a screen someone may look over a shoulder at.
String _maskedPhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('84') && digits.length >= 11) {
    digits = '0${digits.substring(2)}';
  }
  if (digits.length < 8) return raw;
  return '${digits.substring(0, 3)} •••• ${digits.substring(digits.length - 4)}';
}

/// Three numbers of the member side by side: vouchers, recent orders and points. The first two open their lists.
class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.vouchers,
    required this.orders,
    required this.points,
    required this.onVouchers,
    required this.onOrders,
  });
  final String vouchers, orders, points;
  final VoidCallback onVouchers, onOrders;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: _cardDecoration(),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Stat(
              key: const ValueKey('profile-stat-vouchers'),
              value: vouchers,
              label: 'Voucher',
              icon: Icons.confirmation_number_outlined,
              onTap: onVouchers,
            ),
          ),
          const VerticalDivider(
            width: 1,
            indent: 10,
            endIndent: 10,
            color: AppColors.outlineVariant,
          ),
          Expanded(
            child: _Stat(
              key: const ValueKey('profile-stat-orders'),
              value: orders,
              label: 'Đơn gần đây',
              icon: Icons.local_cafe_outlined,
              onTap: onOrders,
            ),
          ),
          const VerticalDivider(
            width: 1,
            indent: 10,
            endIndent: 10,
            color: AppColors.outlineVariant,
          ),
          Expanded(
            child: _Stat(
              key: const ValueKey('profile-stat-points'),
              value: points,
              label: 'Điểm',
              icon: Icons.stars_outlined,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    required this.icon,
    this.onTap,
    super.key,
  });
  final String value, label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: AppColors.secondary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 12.5,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A titled group of rows in one card, separated by thin lines.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0)
          const Divider(height: 1, indent: 54, color: AppColors.outlineVariant),
        children[i],
      ],
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ...rows,
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
    super.key,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;

  /// A destructive row (sign out): red icon and title.
  final bool danger;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(
            icon,
            size: 26,
            color: danger ? AppColors.error : AppColors.secondary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: danger ? AppColors.error : AppColors.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.outline),
        ],
      ),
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
