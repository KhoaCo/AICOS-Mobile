import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class DashboardLoadState extends StatelessWidget {
  const DashboardLoadState({
    required this.isLoading,
    required this.error,
    required this.onRetry,
    super.key,
  });

  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const LinearProgressIndicator();
    if (error == null) return const SizedBox.shrink();
    return Material(
      color: AppColors.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_outlined, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(child: Text(error!, style: const TextStyle(fontSize: 11))),
            TextButton(onPressed: onRetry, child: const Text('Thử lại')),
          ],
        ),
      ),
    );
  }
}
