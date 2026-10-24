import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class SessionBootstrapView extends StatelessWidget {
  const SessionBootstrapView.loading({super.key}) : onRetry = null;

  const SessionBootstrapView.error({required this.onRetry, super.key});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: retry == null
                ? const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(height: 16),
                      Text('Đang khôi phục phiên đăng nhập...'),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        color: AppColors.error,
                        size: 44,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Không thể kiểm tra phiên đăng nhập',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Kiểm tra kết nối mạng hoặc Backend rồi thử lại.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: retry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Thử lại'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
