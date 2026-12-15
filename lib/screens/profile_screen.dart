import 'dart:async';

import 'package:flutter/material.dart';

import '../repositories/demo_notification_repository.dart';
import '../repositories/demo_session_repository.dart';
import '../services/app_dependencies.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation.dart';
import '../widgets/profile/profile_actions_card.dart';
import '../widgets/profile/profile_identity_card.dart';
import '../widgets/profile/profile_permissions_card.dart';
import '../widgets/profile/profile_shift_card.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _sessionRepository = DemoSessionRepository.instance;
  late final Timer _clock;
  var _now = DateTime.now();
  var _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    _sessionRepository.addListener(_refresh);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    _sessionRepository.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _selectNavigation(int index) {
    if (index == 4) return;
    final route = switch (index) {
      0 => '/home',
      1 => '/tables',
      2 => '/orders',
      3 => '/notifications',
      _ => null,
    };
    if (route != null) Navigator.pushReplacementNamed(context, route);
  }

  Future<void> _confirmSessionExit({required bool switchAccount}) async {
    if (_isSigningOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(switchAccount ? 'Đổi tài khoản?' : 'Đăng xuất?'),
        content: Text(
          switchAccount
              ? 'Phiên làm việc hiện tại sẽ kết thúc trên thiết bị này. Bạn có muốn đăng nhập bằng tài khoản khác?'
              : 'Bạn có chắc muốn đăng xuất khỏi AICOS Staff?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: switchAccount
                ? null
                : FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: Text(switchAccount ? 'Đổi tài khoản' : 'Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSigningOut = true);
    final revoked = await AppDependencies.authentication.logout();
    if (!mounted) return;
    _sessionRepository.clear();
    Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    if (!revoked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã đăng xuất trên thiết bị. Hệ thống chưa thể thu hồi phiên do mất kết nối.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _sessionRepository.session;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cá nhân',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              'Tài khoản và ca làm việc',
              style: TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: session == null
          ? _SignedOutState(
              onLogin: () => Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (_) => false,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                ProfileIdentityCard(session: session),
                const SizedBox(height: 12),
                ProfileShiftCard(
                  branchName: session.branchName,
                  shift: session.shift,
                  now: _now,
                ),
                const SizedBox(height: 12),
                ProfilePermissionsCard(role: session.role),
                const SizedBox(height: 12),
                ProfileActionsCard(
                  isBusy: _isSigningOut,
                  onSwitchAccount: () =>
                      _confirmSessionExit(switchAccount: true),
                  onLogout: () => _confirmSessionExit(switchAccount: false),
                ),
              ],
            ),
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 4,
        notificationCount: DemoNotificationRepository.instance.unreadCount,
        onSelected: _selectNavigation,
      ),
    );
  }
}

class _SignedOutState extends StatelessWidget {
  const _SignedOutState({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, color: AppColors.outline, size: 44),
          const SizedBox(height: 10),
          const Text(
            'Phiên đăng nhập không còn hiệu lực',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: onLogin, child: const Text('Đăng nhập lại')),
        ],
      ),
    ),
  );
}
