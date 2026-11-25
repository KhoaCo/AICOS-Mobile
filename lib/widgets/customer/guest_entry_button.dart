import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Separate entry for guests on the login screen. It never touches Staff credentials or sessions.
class GuestEntryButton extends StatelessWidget {
  const GuestEntryButton({required this.onPressed, super.key});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      children: [
        const Row(
          children: [
            Expanded(child: Divider(color: AppColors.outlineVariant)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'hoặc',
                style: TextStyle(color: AppColors.outline, fontSize: 12),
              ),
            ),
            Expanded(child: Divider(color: AppColors.outlineVariant)),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey('guest-entry'),
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primaryContainer),
            ),
            icon: const Icon(Icons.local_cafe_outlined),
            label: const Text(
              'Tiếp tục với tư cách khách',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Xem menu, quét QR bàn và gọi món không cần tài khoản nhân viên.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 12),
        ),
      ],
    ),
  );
}
