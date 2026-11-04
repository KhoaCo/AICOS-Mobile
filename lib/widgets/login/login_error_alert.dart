import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class LoginErrorAlert extends StatelessWidget {
  const LoginErrorAlert({required this.onDismiss, this.message, super.key});

  final VoidCallback onDismiss;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 3)],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.error, size: 20, color: AppColors.error),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Đăng nhập không thành công',
                  style: TextStyle(
                    color: AppColors.onErrorContainer,
                    fontSize: 12,
                    height: 16 / 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message ??
                      'Sai tên đăng nhập hoặc mật khẩu. Vui lòng kiểm tra lại hoặc liên hệ quản lý ca!',
                  style: const TextStyle(
                    color: AppColors.onErrorContainer,
                    fontSize: 12,
                    height: 16 / 12,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 24,
            height: 24,
            child: IconButton(
              tooltip: 'Đóng thông báo',
              padding: EdgeInsets.zero,
              onPressed: onDismiss,
              icon: Icon(
                Icons.close,
                size: 16,
                color: AppColors.onErrorContainer.withValues(alpha: .7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
