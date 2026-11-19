import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// "Dành cho khách" under the staff login form: order at a table without an account, try the member side, or sign up.
class LoginCustomerEntry extends StatelessWidget {
  const LoginCustomerEntry({
    required this.onGuest,
    required this.onDemoMember,
    required this.onRegister,
    this.busy = false,
    super.key,
  });

  final VoidCallback onGuest;
  final VoidCallback onDemoMember;
  final VoidCallback onRegister;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceContainerHighest),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(
                Icons.local_cafe_outlined,
                color: AppColors.primaryContainer,
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Dành cho khách',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Gọi món tại bàn không cần tài khoản. Đăng nhập để đặt mang đi, tích điểm và dùng voucher.',
            style: TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 13,
              height: 18 / 13,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('login-guest'),
            onPressed: busy ? null : onGuest,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.qr_code_scanner, size: 20),
            label: const Text('Gọi món tại bàn / Xem thực đơn'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('login-demo-member'),
            onPressed: busy ? null : onDemoMember,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              minimumSize: const Size.fromHeight(46),
              side: const BorderSide(color: AppColors.outlineVariant),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.person_outline, size: 20),
            label: const Text('Vào thử bằng tài khoản khách (demo)'),
          ),
          TextButton(
            key: const Key('login-register'),
            onPressed: busy ? null : onRegister,
            child: const Text('Chưa có tài khoản? Đăng ký khách hàng'),
          ),
        ],
      ),
    );
  }
}
