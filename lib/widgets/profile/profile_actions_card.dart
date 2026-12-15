import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class ProfileActionsCard extends StatelessWidget {
  const ProfileActionsCard({
    required this.onSwitchAccount,
    required this.onLogout,
    this.isBusy = false,
    super.key,
  });

  final VoidCallback onSwitchAccount;
  final VoidCallback onLogout;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceContainerLowest,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.outlineVariant),
      ),
      child: Column(
        children: [
          ListTile(
            key: const ValueKey('profile-switch-account-action'),
            leading: const Icon(Icons.switch_account_outlined),
            title: const Text('Đổi tài khoản'),
            subtitle: const Text('Kết thúc phiên hiện tại và đăng nhập lại'),
            trailing: isBusy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            onTap: isBusy ? null : onSwitchAccount,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            key: const ValueKey('profile-logout-action'),
            leading: const Icon(Icons.logout, color: AppColors.error),
            title: const Text(
              'Đăng xuất',
              style: TextStyle(color: AppColors.error),
            ),
            subtitle: const Text('Thoát khỏi AICOS Staff trên thiết bị này'),
            trailing: const Icon(Icons.chevron_right, color: AppColors.error),
            onTap: isBusy ? null : onLogout,
          ),
        ],
      ),
    );
  }
}
